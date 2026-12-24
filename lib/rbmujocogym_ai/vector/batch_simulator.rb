# frozen_string_literal: true

require 'etc'

module RbMuJoCoGymAI
  # Wykonuje kroki wielu symulacji naraz na wątkach MuJoCo (mjb_step). Wątki te nie korzystają z interpretera Ruby,
  # więc liczą naprawdę równolegle. Wyniki są takie same jak ze zwykłych kroków, co do bitu.
  #
  # Stan każdej symulacji jest kopiowany do wspólnego zestawu, a po krokach wraca do niej cała struktura mjData.
  #
  # @private
  class BatchSimulator
    STATE = MuJoCo::MJSTATE_INTEGRATION
    SIZES = %i[nq nv nu na nbody njnt ngeom nsite nmocap neq nsensordata ntendon].freeze

    attr_reader :threads

    # Tyle razy mierzony jest każdy sposób liczenia przed wyborem szybszego.
    TRIALS = 5

    # threads: liczba wątków, najwyżej tyle co symulacji. Domyślnie tyle co procesorów, a w małych modelach, w których
    # kopiowanie stanu trwa dłużej niż same kroki, jeden.
    def initialize(simulations, threads: nil)
      @simulations = simulations
      @threads = (threads || Etc.nprocessors).clamp(1, simulations.size)
      @times = { parallel: [], direct: [] } unless threads
      @memory = []
      ObjectSpace.define_finalizer(self, self.class.release(@memory))
      # Modele mogą się różnić wartościami, np. położeniem celu, ale nie budową.
      return if simulations.map { |simulation| sizes(simulation.model) }.uniq.size == 1

      raise ArgumentError, 'Simulations need models of the same structure'
    end

    # Usuwa zestaw i kończy jego wątki dokładnie raz: z close albo przy usuwaniu obiektu, także na końcu programu.
    # Ruby usuwa wtedy z pamięci bibliotekę MuJoCo, a wątek, który jeszcze w niej działa, kończy program awarią.
    def self.release(memory)
      proc do
        batch, process = memory.shift(2)
        # Po fork wątki ma tylko proces, który je utworzył. W innym mjb_deleteBatch czekałoby na nie bez końca.
        MuJoCo.mjb_delete_batch(batch) if batch && process == Process.pid
      end
    end

    # steps: { numer symulacji => liczba kroków }.
    def step(steps)
      return step_directly(steps) if threads == 1 || steps.size == 1
      return step_in_parallel(steps) unless @times && steps.size == @simulations.size

      choose(steps)
    end

    def close
      self.class.release(@memory).call
      @batch = nil
    end

    private

    # Oba sposoby dają ten sam wynik, więc można je zmieniać w trakcie. Pierwszy pomiar obejmuje przygotowanie zestawu
    # i jest pomijany.
    def choose(steps)
      kind = @times[:parallel].size > @times[:direct].size ? :direct : :parallel
      start = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      kind == :direct ? step_directly(steps) : step_in_parallel(steps)
      @times[kind] << (Process.clock_gettime(Process::CLOCK_MONOTONIC) - start)
      return if @times[:direct].size <= TRIALS

      medians = @times.transform_values { |values| values.drop(1).sort[TRIALS / 2] }
      @threads = 1 if medians[:direct] < medians[:parallel]
      @times = nil
    end

    def step_in_parallel(steps)
      batch
      steps.each_key { |index| save_state(index) }
      steps.group_by(&:last).each { |count, group| run(group.map(&:first), count) }
      steps.each_key { |index| Engine.batch_data(batch, index, @simulations[index].data.to_ptr) }
    end

    def sizes(model) = SIZES.map { |name| model.public_send(name) }

    def step_directly(steps)
      steps.each { |index, count| @simulations[index].step(count) }
    end

    # Zestaw powstaje przy pierwszych krokach.
    def batch
      @batch ||= begin
        config = MuJoCo::MjBatchConfig.new.tap { |empty| MuJoCo.mjb_default_config(empty) }
        config.nthread = threads
        config.persistent = true
        message = +''
        created = MuJoCo.mjb_make_batch(@simulations.first.model, @simulations.size, config, message, 1000)
        raise Error, "Cannot create a batch of simulations: #{message}" if created.nil? || created.null?

        @memory.push(created, Process.pid)
        use_models(created)
        @state = MuJoCo.mjb_state(created).then { |state| state.respond_to?(:to_ptr) ? state.to_ptr : state }
        @row_bytes = MuJoCo.mjb_nstate(created) * DoubleView::BYTES
        created
      end
    end

    # Każda symulacja liczy na swoim modelu, a nie na kopii pierwszego.
    def use_models(batch)
      @models = FFI::MemoryPointer.new(:pointer, @simulations.size)
      @models.write_array_of_pointer(@simulations.map { |simulation| simulation.model.to_ptr })
      MuJoCo.mjb_set_models(batch, @models)
    end

    def save_state(index)
      simulation = @simulations[index]
      Engine.get_state(simulation.model.to_ptr, simulation.data.to_ptr, @state + (index * @row_bytes), STATE)
    end

    def run(indices, count)
      return if MuJoCo.mjb_step(batch, indices, indices.size, count, MuJoCo::MJSTAGE_NONE).zero?

      failed = indices.find { |index| !MuJoCo.mjb_error(batch, index).to_s.empty? }
      raise Error, "Simulation #{failed} failed: #{failed && MuJoCo.mjb_error(batch, failed)}"
    end
  end
end
