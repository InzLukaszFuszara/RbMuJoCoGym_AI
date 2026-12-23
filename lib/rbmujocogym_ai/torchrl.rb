# frozen_string_literal: true

require 'rbmujocogym_ai'
require 'rbtorchrl_ai'

require_relative 'torchrl/hindsight'
require_relative 'torchrl/multi_agent'

module RbMuJoCoGymAI
  # Połączenie z gemem rbtorchrl_ai. Wczytuje je osobne: require 'rbmujocogym_ai/torchrl'.
  #
  #   env = RbMuJoCoGymAI::TorchRL.wrap(RbMuJoCoGymAI.make('FetchReach-v4'), seed: 0)
  #   env.rollout(50)[:next, :reward].sizes # => [50, 1]
  module TorchRL
    # Kopiuje środowisko, zmieniając nazwy zadań kuchni ('light switch') na symbole, których wymaga TensorDict.
    class SymbolKeys < Wrappers::Wrapper
      def reset(seed: nil, options: nil)
        observation, info = env.reset(seed: seed, options: options)
        [TorchRL.symbolize(observation), info]
      end

      def step(action)
        observation, *rest = env.step(action)
        [TorchRL.symbolize(observation), *rest]
      end
    end

    module_function

    # Środowisko RbTorchRLAI::Envs::GymLikeEnv. Obserwacje mają typ dtype, a akcje granice z action_space.
    # from_pixels: dodaje obraz pod kluczem :pixels (Wrappers::PixelObservation).
    def wrap(env, seed: nil, dtype: :float32, from_pixels: false)
      env = Wrappers::PixelObservation.new(env) if from_pixels
      RbTorchRLAI::Envs::GymLikeEnv.new(SymbolKeys.new(env), seed: seed, action_spec: spec(env.action_space, dtype),
                                                             observation_spec: spec(env.observation_space, dtype))
    end

    # Środowisko wielu agentów z grupą :agents, np. dla RbTorchRLAI::Objectives::MAPPOLoss.
    def wrap_multi_agent(env, seed: nil, dtype: :float32) = MultiAgent.new(env, seed: seed, dtype: dtype)

    # Specyfikacja RbTorchRLAI::Data odpowiadająca przestrzeni.
    def spec(space, dtype = :float32)
      if space.is_a?(Spaces::Dict)
        return RbTorchRLAI::Data::Composite.new(space.spaces.to_h { |key, item| [symbol(key), spec(item, dtype)] })
      end
      return RbTorchRLAI::Data::Unbounded.new(shape: space.shape, dtype: dtype) unless space.bounded?

      bounds = [space.low, space.high].map { |values| Tensors.vector(values, dtype).reshape(space.shape) }
      RbTorchRLAI::Data::Bounded.new(low: bounds[0], high: bounds[1], shape: space.shape, dtype: dtype)
    end

    def symbolize(value)
      value.is_a?(Hash) ? value.to_h { |key, item| [symbol(key), symbolize(item)] } : value
    end

    def symbol(key) = key.to_s.tr(' ', '_').to_sym
  end
end
