# frozen_string_literal: true

require 'rbmujocogym_ai'
require 'rbtorchrl_ai'

require_relative 'torchrl/hindsight'
require_relative 'torchrl/pictures'
require_relative 'torchrl/multi_agent'
require_relative 'torchrl/single'
require_relative 'torchrl/vector'

module RbMuJoCoGymAI
  # Połączenie z gemem rbtorchrl_ai. Wczytuje je osobne: require 'rbmujocogym_ai/torchrl'.
  #
  #   env = RbMuJoCoGymAI::TorchRL.wrap(RbMuJoCoGymAI.make('FetchReach-v4'), seed: 0)
  #   env.rollout(50)[:next, :reward].sizes # => [50, 1]
  module TorchRL
    # Kopiuje środowisko, zmieniając nazwy zadań kuchni ('light switch') na symbole, których wymaga TensorDict.
    class SymbolKeys < Wrappers::Wrapper
      # Reset z kluczami Symbol.
      def reset(seed: nil, options: nil)
        observation, info = env.reset(seed: seed, options: options)
        [TorchRL.symbolize(observation), info]
      end

      # Krok z kluczami Symbol.
      def step(action)
        observation, *rest = env.step(action)
        [TorchRL.symbolize(observation), *rest]
      end
    end

    module_function

    # Środowisko Single, czyli RbTorchRLAI::Envs::GymLikeEnv z obrazem. Obserwacje mają typ dtype, a akcje
    # granice z action_space.
    # from_pixels: dodaje obraz pod kluczem :pixels (Wrappers::PixelObservation).
    def wrap(env, seed: nil, dtype: :float32, from_pixels: false)
      env = Wrappers::PixelObservation.new(env) if from_pixels
      Single.new(SymbolKeys.new(env), seed: seed, action_spec: spec(env.action_space, dtype),
                                      observation_spec: spec(env.observation_space, dtype))
    end

    # Środowisko wielu agentów z grupą :agents, np. dla RbTorchRLAI::Objectives::MAPPOLoss.
    def wrap_multi_agent(env, seed: nil, dtype: :float32) = MultiAgent.new(env, seed: seed, dtype: dtype)

    # Kilka kopii środowiska z batch_size [n]:
    #   TorchRL.wrap_vector(RbMuJoCoGymAI.make_vec('FetchReach-v4', 8, autoreset: :disabled), seed: 0)
    def wrap_vector(env, seed: nil, dtype: :float32) = Vector.new(env, seed: seed, dtype: dtype)

    # Kroki epizodów jako TensorDict z wpisem :next, gotowe do bufora i strat uczenia offline.
    #
    # episodes: Datasets::Dataset, jego część (np. dataset.first(10)) albo epizody z Datasets::Recorder. Obserwacje
    # końcowe trafiają do :next, więc kroki sąsiednich epizodów się nie mieszają.
    def transitions(episodes, dtype: :float32)
      RbTorchRLAI::TensorDict.cat(episodes.map { |episode| episode_transitions(episode, dtype) }, 0)
    end

    def episode_transitions(episode, dtype)
      steps = episode.total_steps
      observations = symbolize(episode.observations)
      observations = { observation: observations } unless observations.is_a?(Hash)
      current, following = [0, 1].map { |start| slice(observations, start, steps, dtype) }
      terminated, truncated = [episode.terminations, episode.truncations].map { |flags| flags.unsqueeze(-1) }
      following.update(reward: episode.rewards.to(dtype).unsqueeze(-1), done: terminated | truncated,
                       terminated: terminated, truncated: truncated)
      current.update(action: episode.actions.to(dtype), next: following)
    end
    private_class_method :episode_transitions

    def slice(value, start, steps, dtype)
      return value.narrow(0, start, steps).to(dtype) unless value.is_a?(Hash)

      RbTorchRLAI::TensorDict.new(value.transform_values { |item| slice(item, start, steps, dtype) }, [steps])
    end
    private_class_method :slice

    # Specyfikacja RbTorchRLAI::Data odpowiadająca przestrzeni.
    def spec(space, dtype = :float32)
      if space.is_a?(Spaces::Dict)
        return RbTorchRLAI::Data::Composite.new(space.spaces.to_h { |key, item| [symbol(key), spec(item, dtype)] })
      end
      return RbTorchRLAI::Data::Unbounded.new(shape: space.shape, dtype: dtype) unless space.bounded?

      bounds = [space.low, space.high].map { |values| Tensors.vector(values, dtype).reshape(space.shape) }
      RbTorchRLAI::Data::Bounded.new(low: bounds[0], high: bounds[1], shape: space.shape, dtype: dtype)
    end

    # Zamienia klucze obserwacji, także zagnieżdżone, na Symbol.
    def symbolize(value)
      value.is_a?(Hash) ? value.to_h { |key, item| [symbol(key), symbolize(item)] } : value
    end

    # Nazwa jako Symbol, ze znakiem `_` zamiast spacji.
    def symbol(key) = key.to_s.tr(' ', '_').to_sym
  end
end
