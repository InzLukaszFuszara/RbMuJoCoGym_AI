# frozen_string_literal: true

module RbMuJoCoGymAI
  # Kilka środowisk w jednym. Obserwacje, nagrody i końce epizodów są wsadami z wymiarem środowisk na początku:
  #
  # * <tt>reset(seed: nil, options: nil)</tt> zwraca [obserwacje, info],
  # * <tt>step(akcje)</tt> zwraca [obserwacje, nagrody [n], terminated [n], truncated [n], info].
  #
  # info to tablica z jednym Hash na środowisko. Kroki symulacji wszystkich środowisk liczone
  # są razem na wątkach MuJoCo.
  class VectorEnv
    # Dozwolone wartości `autoreset`.
    AUTORESETS = %i[next_step same_step disabled].freeze

    attr_reader :envs, :autoreset, :single_observation_space, :single_action_space

    # Blok tworzy jedno środowisko; może przyjąć jego numer.
    #
    # autoreset: co się dzieje po końcu epizodu.
    # * :next_step – następny krok pomija akcję tego środowiska i zwraca początek nowego epizodu z nagrodą 0,
    # * :same_step – ten sam krok zwraca początek nowego epizodu, a ostatnia obserwacja jest w info[:final_observation],
    # * :disabled – trzeba wywołać reset(mask: ...).
    # threads: liczba wątków symulacji, domyślnie tyle co procesorów.
    def initialize(num_envs, threads: nil, autoreset: :next_step, &factory)
      raise ArgumentError, 'VectorEnv needs a block that creates one environment' unless factory
      raise ArgumentError, 'num_envs must be positive' unless num_envs.positive?
      raise ArgumentError, "Unknown autoreset #{autoreset.inspect}" unless AUTORESETS.include?(autoreset)

      @autoreset = autoreset
      @envs = []
      num_envs.times { |index| @envs << (factory.arity.zero? ? factory.call : factory.call(index)) }
      @single_observation_space = envs.first.observation_space
      @single_action_space = envs.first.action_space
      @simulator = create_simulator(threads)
      @observations = []
      @finished = Array.new(num_envs, false)
    rescue StandardError
      @envs&.each(&:close)
      raise
    end

    # Liczba środowisk.
    def num_envs = envs.size

    # Liczba wątków symulacji.
    def threads = @simulator ? @simulator.threads : 1

    # seed: liczba (kolejne środowiska dostają seed, seed + 1, ...), tablica ziaren albo nil.
    # mask: tablica albo tensor bool; resetowane są tylko wybrane środowiska, a pozostałe zwracają bieżącą obserwację.
    def reset(seed: nil, options: nil, mask: nil)
      selected = mask ? selected(mask) : [*0...num_envs]
      seeds = seed.is_a?(Integer) ? [*seed...(seed + num_envs)] : Array(seed)
      raise ArgumentError, "Expected #{num_envs} seeds, got #{seeds.size}" unless [0, num_envs].include?(seeds.size)

      infos = Array.new(num_envs) { {} }
      run(selected) { |env, index| env.reset(seed: seeds[index], options: options) }.each do |index, result|
        start_episode(index, result.first)
        infos[index] = result.last
      end
      raise ResetNeededError, 'The first reset cannot have a mask' if @observations.compact.size < num_envs

      [Tensors.stack(@observations), infos]
    end

    # actions: tensor [n, rozmiar akcji] albo tablica n akcji.
    def step(actions)
      check_started
      actions = split(actions)
      results = run([*0...num_envs]) { |env, index| @finished[index] ? restart(env) : env.step(actions[index]) }
      results = results.sort_by(&:first).map(&:last)
      results.each_with_index { |result, index| record(index, result) }
      restart_finished(results) if autoreset == :same_step
      rewards, terminated, truncated, infos = results.map { |result| result.drop(1) }.transpose
      [Tensors.stack(@observations), Tensors.vector(rewards.map(&:to_f)), Tensors.flags(terminated),
       Tensors.flags(truncated), infos]
    end

    # Obrazy wszystkich środowisk.
    def render = envs.map(&:render)

    # Jedna losowa akcja dla każdego środowiska: tensor [n, rozmiar akcji].
    def sample_actions = RbTorchAI.stack(envs.map { |env| env.action_space.sample }, 0)

    # Zwalnia wątki i wszystkie środowiska.
    def close
      @simulator&.close
      envs.each(&:close)
    end

    # Krótki opis z liczbą środowisk.
    def inspect = "#<#{self.class} #{num_envs} x #{envs.first.inspect}>"

    private

    def check_started
      raise ResetNeededError, 'Call reset before the first step' if @observations.empty?
      return unless autoreset == :disabled && @finished.any?

      raise ResetNeededError, 'Some episodes are over, call reset with a mask'
    end

    # Własne środowiska bez symulacji działają kolejno.
    def create_simulator(threads)
      return unless envs.all? { |env| env.unwrapped.respond_to?(:simulation) }

      @simulations = envs.map { |env| env.unwrapped.simulation }
      @plain = envs.all? { |env| plain?(env) }
      BatchSimulator.new(@simulations, threads: threads)
    end

    # Wywołuje blok dla wybranych środowisk. Każde działa we własnym Fiber, który zatrzymuje się, gdy potrzebuje kroków
    # symulacji. Gdy zatrzymają się wszystkie, kroki liczone są razem.
    def run(indices, &block)
      return indices.map { |index| [index, call(index, &block)] } unless @simulator

      results = {}
      collect(indices.to_h { |index| [index, Fiber.new { [:done, call(index, &block)] }] }, results)
      results.to_a
    end

    def call(index)
      return yield(envs[index], index) unless @plain

      Tensors.plain { yield(envs[index], index) }
    end

    def collect(fibers, results)
      pause = ->(_simulation, count) { Fiber.yield([:steps, count]) }
      until fibers.empty?
        steps = {}
        fibers.keys.each do |index| # rubocop:disable Style/HashEachMethods
          kind, value = resume(fibers[index], @simulations[index], pause)
          next steps[index] = value if kind == :steps

          results[index] = value
          fibers.delete(index)
        end
        @simulator.step(steps) unless steps.empty?
      end
    end

    # Poza tą metodą środowisko wykonuje kroki samo, więc można go też używać osobno.
    def resume(fiber, simulation, pause)
      simulation.stepper = pause
      fiber.resume
    ensure
      simulation.stepper = nil
    end

    def restart(env)
      observation, info = env.reset
      [observation, 0.0, false, false, info]
    end

    def record(index, result)
      observation, _reward, terminated, truncated = result
      @observations[index] = observation
      @finished[index] = terminated || truncated
    end

    def start_episode(index, observation)
      @observations[index] = observation
      @finished[index] = false
    end

    def restart_finished(results)
      finished = @finished.each_index.select { |index| @finished[index] }
      run(finished) { |env, _index| env.reset }.each do |index, (observation, info)|
        final = { final_observation: tensors(@observations[index]), final_info: results[index].last }
        results[index][-1] = info.merge(final)
        start_episode(index, observation)
      end
    end

    def selected(mask)
      mask = Tensors.floats(mask.flatten.to(:float64)).map(&:positive?) unless mask.is_a?(Array)
      raise ArgumentError, "Expected a mask of #{num_envs} values, got #{mask.size}" unless mask.size == num_envs

      mask.each_index.select { |index| mask[index] }
    end

    def split(actions)
      return actions if actions.is_a?(Array) && actions.size == num_envs

      size = single_action_space.low.size
      values = Tensors.floats(actions)
      return values.each_slice(size).to_a if values.size == num_envs * size

      raise ArgumentError, "Expected #{num_envs} actions of #{size} values, got #{values.size} values"
    end

    # Własne klasy i nakładki mogą liczyć na tensorach, więc tylko środowiska gema oddają same tablice.
    def plain?(env)
      return false unless env.class.name&.start_with?('RbMuJoCoGymAI::')

      env.is_a?(Wrappers::Wrapper) ? plain?(env.env) : true
    end

    def tensors(value)
      case value
      when Hash then value.transform_values { |item| tensors(item) }
      when Array then Tensors.vector(value)
      else value
      end
    end
  end
end
