# frozen_string_literal: true

module RbMuJoCoGymAI
  module TorchRL
    # Środowisko wielu agentów jako EnvBase z gema rbtorchrl_ai. Tworzy je TorchRL.wrap_multi_agent.
    #
    # Agenci z przestrzeniami tego samego kształtu tworzą grupę :agents, w której :observation i :action mają wymiar
    # agentów na początku. W przeciwnym razie każdy agent ma osobny wpis: :agent_0, :agent_1 itd. Wpis :state to pełny
    # stan dla wspólnego krytyka, a :reward jest wspólną nagrodą.
    class MultiAgent < RbTorchRLAI::Envs::EnvBase
      Data = RbTorchRLAI::Data
      private_constant :Data

      # Środowisko Envs::MultiAgentEnv oraz grupy: { nazwa grupy => agenci }.
      attr_reader :source, :groups

      def initialize(source, seed: nil, dtype: :float32)
        super(seed: seed)
        @source = source
        @dtype = dtype
        @pending_seed = seed
        agents = source.possible_agents
        @groups = same_shapes? ? { agents: agents } : agents.to_h { |agent| [agent, [agent]] }
        make_specs
      end

      # Ziarno następnego resetu.
      def seed=(value)
        super
        @pending_seed = value
      end

      # Reset w postaci oczekiwanej przez EnvBase z rbtorchrl_ai.
      def reset_env(_dict)
        observations, = source.reset(seed: @pending_seed)
        @pending_seed = nil
        read(observations)
      end

      # Krok w postaci oczekiwanej przez EnvBase z rbtorchrl_ai.
      def step_env(dict)
        observations, *results = source.step(actions(dict))
        reward, terminated, truncated = results.first(3).map { |values| values.values.first }
        read(observations).update(reward: RbTorchAI.tensor([reward], dtype: @dtype), terminated: [terminated],
                                  truncated: [truncated])
      end

      # Zamyka środowisko.
      def close = source.close

      private

      def same_shapes?
        [source.observation_spaces, source.action_spaces].all? { |spaces| spaces.values.map(&:shape).uniq.size == 1 }
      end

      def grouped? = groups.key?(:agents)

      def make_specs
        observations = group_specs(:observation, source.observation_spaces)
        state = Data::Unbounded.new(shape: source.state.sizes, dtype: @dtype)
        self.observation_spec = Data::Composite.new({ **observations, state: state })
        self.action_spec = Data::Composite.new(group_specs(:action, source.action_spaces))
        self.reward_spec = Data::Unbounded.new(shape: [1], dtype: @dtype)
      end

      def group_specs(key, spaces)
        groups.transform_values do |agents|
          specs = agents.map { |agent| TorchRL.spec(spaces.fetch(agent), @dtype) }
          next Data::Composite.new({ key => specs.first }) unless grouped?

          Data::Composite.new({ key => specs.first.expand([agents.size]) }, shape: [agents.size])
        end
      end

      def actions(dict)
        groups.each_with_object({}) do |(group, agents), result|
          action = dict.get([group, :action])
          agents.each_with_index { |agent, index| result[agent] = grouped? ? action[index] : action }
        end
      end

      def read(observations)
        entries = groups.to_h do |group, agents|
          values = agents.map { |agent| observations.fetch(agent) }
          values = grouped? ? RbTorchAI.stack(values, 0) : values.first
          size = grouped? ? [agents.size] : []
          [group, RbTorchRLAI::TensorDict.new({ observation: values.to(@dtype) }, size)]
        end
        RbTorchRLAI::TensorDict.new({ **entries, state: source.state.to(@dtype) })
      end
    end
  end
end
