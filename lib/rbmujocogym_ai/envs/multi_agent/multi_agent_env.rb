# frozen_string_literal: true

module RbMuJoCoGymAI
  module Envs
    # Robot, którego stawami steruje kilku agentów (MaMuJoCo). Interfejs jest taki jak ParallelEnv z PettingZoo:
    #
    # * <tt>reset(seed: nil)</tt> zwraca [obserwacje, info],
    # * <tt>step(akcje)</tt> zwraca [obserwacje, nagrody, terminated, truncated, info].
    #
    # Każdy z tych wyników i akcje to Hash z kluczami :agent_0, :agent_1 itd. Nagroda i koniec epizodu są wspólne.
    class MultiAgentEnv
      # Co agent widzi u siebie, a co u sąsiadów (na każdej większej odległości).
      CATEGORIES = {
        'Ant' => %i[qpos qvel cfrc_ext], 'ManySegmentAnt' => %i[qpos qvel cfrc_ext],
        'Humanoid' => %i[qpos qvel cinert cvel qfrc_actuator cfrc_ext],
        'HumanoidStandup' => %i[qpos qvel cinert cvel qfrc_actuator cfrc_ext],
        'CoupledHalfCheetah' => %i[qpos qvel ten_J ten_length ten_velocity],
        'Reacher' => %i[qpos qvel fingertip_dist]
      }.freeze

      # possible_agents: wszyscy agenci. agents: agenci trwającego epizodu, po jego końcu pusta tablica.
      attr_reader :scenario, :single_agent_env, :possible_agents, :agents, :observation_spaces, :action_spaces,
                  :factorization

      # agent_conf: podział, np. '4x2' to 4 agentów po 2 stawy; nil to jeden agent, który widzi wszystko.
      # agent_obsk: jak dalekie stawy widzi agent (0: tylko własne); nil jak wyżej.
      # factorization: własny podział zamiast agent_conf. env: własne środowisko zamiast wybranego przez scenario.
      # Pozostałe opcje trafiają do środowiska jednego agenta.
      def initialize(scenario, agent_conf = nil, agent_obsk: 1, factorization: nil, local_categories: nil,
                     global_categories: %i[qpos qvel], env: nil, **options)
        @scenario = scenario.to_s
        @single_agent_env = env || create_env(agent_conf, options)
        @factorization = choose_factorization(factorization, agent_conf, agent_obsk)
        prepare_observations(agent_obsk, local_categories, global_categories) if @factorization
        @possible_agents = Array.new(@factorization ? partition.size : 1) { |index| :"agent_#{index}" }.freeze
        @agents = []
        check_actions
        make_spaces
      rescue StandardError
        @single_agent_env&.close
        raise
      end

      # Zaczyna epizod. Zwraca obserwacje i `info` według agentów.
      def reset(seed: nil, options: nil)
        _observation, info = single_agent_env.reset(seed: seed, options: options)
        @agents = possible_agents
        [observations, share(info)]
      end

      # Hash akcji według agentów. Zwraca pięć Hashy według agentów, a nagroda jest wspólna.
      def step(actions)
        result = single_agent_env.step(map_local_actions_to_global_action(actions))
        reward, terminated, truncated, info = result.drop(1)
        @agents = [] if terminated || truncated
        [observations, *[reward, terminated, truncated, info].map { |value| share(value) }]
      end

      # Obserwacja środowiska jednego agenta, czyli pełny stan.
      def state = core.observation

      # Obserwacje wszystkich agentów w bieżącym stanie.
      def observations
        return { possible_agents.first => state } unless factorization

        values = {}
        possible_agents.zip(@readers).to_h { |agent, reader| [agent, Tensors.vector(reader.read(values))] }
      end

      # Przestrzeń obserwacji agenta.
      def observation_space(agent) = observation_spaces.fetch(agent)

      # Przestrzeń akcji agenta.
      def action_space(agent) = action_spaces.fetch(agent)

      # Symulacja całego robota.
      def simulation = core.simulation

      # Czas jednego kroku w sekundach.
      def dt = core.dt

      # Obraz robota; tryby i opcje są takie jak w środowisku jednego agenta.
      def render(...) = single_agent_env.render(...)

      # Zamyka całe środowisko.
      def close = single_agent_env.close

      # Składa akcje agentów w akcję całego robota.
      def map_local_actions_to_global_action(actions)
        parts = possible_agents.map do |agent|
          values = Tensors.floats(actions.fetch(agent) { raise ArgumentError, "No action for #{agent}" })
          size = action_space(agent).low.size
          raise ArgumentError, "Action of #{agent} needs #{size} values, got #{values.size}" if values.size != size

          values
        end
        return parts.first unless factorization

        partition.zip(parts).flat_map { |nodes, values| nodes.map(&:action).zip(values) }.sort_by(&:first).map(&:last)
      end

      # Dzieli akcję całego robota między agentów.
      def map_global_action_to_local_actions(action)
        values = Tensors.floats(action)
        return { possible_agents.first => Tensors.vector(values) } unless factorization

        possible_agents.zip(partition).to_h do |agent, nodes|
          [agent, Tensors.vector(values.values_at(*nodes.map(&:action)))]
        end
      end

      # Obserwacje agentów, które odpowiadają podanemu stanowi.
      def map_global_state_to_local_observations(state)
        values = Tensors.floats(state)
        observation_mapping.transform_values { |indices| Tensors.vector(values.values_at(*indices)) }
      end

      # Stan odtworzony z obserwacji agentów. Zgłasza błąd, gdy któregoś jego elementu nie widzi żaden agent.
      def map_local_observations_to_global_state(observations)
        state = Array.new(core.observation_space.shape.first)
        observation_mapping.each do |agent, indices|
          indices.zip(Tensors.floats(observations.fetch(agent))) { |index, value| state[index] = value }
        end
        raise Error, 'No agent observes some elements of the state' if state.any?(&:nil?)

        Tensors.vector(state)
      end

      # Krótki opis ze scenariuszem i liczbą agentów.
      def inspect = "#<#{self.class} #{scenario} #{possible_agents.size} agents>"

      private

      def core = single_agent_env.unwrapped
      def partition = factorization.agents
      def share(value) = possible_agents.to_h { |agent| [agent, value] }

      def choose_factorization(factorization, agent_conf, agent_obsk)
        return if agent_obsk.nil?

        factorization || (Robots.factorization(scenario, agent_conf) if agent_conf)
      end

      def create_env(agent_conf, options)
        case scenario
        when 'ManySegmentAnt'
          SegmentModels.ant(Robots.segments(agent_conf).inject(:*)) do |path|
            RbMuJoCoGymAI.make('Ant-v5', model_path: path, **options)
          end
        when 'ManySegmentSwimmer'
          SegmentModels.swimmer(Robots.segments(agent_conf).inject(:*)) do |path|
            RbMuJoCoGymAI.make('Swimmer-v5', model_path: path, **options)
          end
        else RbMuJoCoGymAI.make("#{scenario}-v5", **options)
        end
      end

      def prepare_observations(depth, local_categories, global_categories)
        local_categories ||= default_categories(depth)
        raise ArgumentError, "local_categories needs #{depth + 1} levels" if local_categories.size <= depth

        @readers = partition.each_index.map do |agent|
          AgentObservation.new(core, factorization.neighborhood(agent, depth), local_categories,
                               factorization.globals, global_categories)
        end
      end

      def default_categories(depth) = [CATEGORIES.fetch(scenario, %i[qpos qvel]), *([%i[qpos]] * depth)]

      # Każdą akcją robota musi sterować dokładnie jeden agent.
      def check_actions
        return unless factorization

        actions = partition.flatten(1).map(&:action)
        return if actions.none?(&:nil?) && actions.sort == [*0...core.action_space.low.size]

        raise ArgumentError, "Every action needs exactly one agent, got #{actions.inspect}"
      end

      def make_spaces
        space = core.action_space
        @action_spaces = possible_agents.each_with_index.to_h do |agent, index|
          indices = factorization ? partition[index].map(&:action) : [*0...space.low.size]
          [agent, Spaces::Box.new(space.low.values_at(*indices), space.high.values_at(*indices), dtype: :float32)]
        end
        @observation_spaces = observations.transform_values do |values|
          Spaces::Box.new(-Float::INFINITY, Float::INFINITY, shape: values.sizes)
        end
      end

      # Indeksy stanu, z których składa się obserwacja każdego agenta.
      def observation_mapping
        @observation_mapping ||= begin
          all = [*0...core.observation_space.shape.first]
          factorization ? possible_agents.zip(@readers.map { |reader| indices_of(reader) }).to_h : share(all)
        end
      end

      def indices_of(reader)
        addresses = reader.addresses if core.respond_to?(:layout)
        raise Error, "Observations of #{scenario} agents are not elements of the state" unless addresses

        positions = state_positions
        addresses.map do |address|
          positions.fetch(address) { raise Error, "The state has no #{address.join(' ')}" }
        end
      end

      def state_positions
        @state_positions ||= core.layout.flat_map do |category, indices|
          Vec.pick([*0...core.category_values(category).size], indices).map { |index| [category, index] }
        end.each_with_index.to_h
      end
    end
  end
end
