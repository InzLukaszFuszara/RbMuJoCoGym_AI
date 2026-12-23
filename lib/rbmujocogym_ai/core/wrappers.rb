# frozen_string_literal: true

module RbMuJoCoGymAI
  # Nakładki na środowisko. Metody, których nakładka nie zmienia, trafiają do środowiska.
  module Wrappers
    # Klasa bazowa nakładek; env to opakowane środowisko.
    class Wrapper < SimpleDelegator
      # Opakowane środowisko.
      def env = __getobj__

      # Środowisko bez żadnego opakowania.
      def unwrapped = env.unwrapped
    end

    # Rysuje klatkę w oknie po każdym reset i step.
    class HumanRendering < Wrapper
      # Reset i odświeżenie okna.
      def reset(seed: nil, options: nil) = env.reset(seed: seed, options: options).tap { env.render }

      # Krok i odświeżenie okna.
      def step(action) = env.step(action).tap { env.render }
    end

    # Dodaje do obserwacji obraz pod kluczem :pixels, w trybie render_mode podanym w make. Jest to tensor float32
    # [kanały, wysokość, szerokość]: 3 kanały kolorów od 0 do 1, 1 kanał głębi albo 4 kanały dla rgbd_tuple.
    # Obserwacja, która była tensorem, trafia pod klucz :observation.
    class PixelObservation < Wrapper
      # Liczba kanałów obrazu w każdym trybie.
      CHANNELS = { 'rgb_array' => 3, 'depth_array' => 1, 'rgbd_tuple' => 4 }.freeze

      attr_reader :observation_space

      def initialize(env)
        super
        channels = CHANNELS.fetch(env.render_mode) do |mode|
          raise ArgumentError, "Pixels need render_mode #{CHANNELS.keys.join(', ')}, got #{mode.inspect}"
        end
        shape = [channels, env.rendering.height, env.rendering.width]
        spaces = env.observation_space.is_a?(Spaces::Dict) ? env.observation_space.spaces : nil
        spaces ||= { observation: env.observation_space }
        @observation_space = Spaces::Dict.new(spaces.merge(pixels: Spaces::Box.new(0.0, 1.0, shape: shape,
                                                                                             dtype: :float32)))
      end

      # Reset z obrazem w obserwacji.
      def reset(seed: nil, options: nil)
        observation, info = env.reset(seed: seed, options: options)
        [with_pixels(observation), info]
      end

      # Krok z obrazem w obserwacji.
      def step(action)
        observation, *rest = env.step(action)
        [with_pixels(observation), *rest]
      end

      private

      def with_pixels(observation)
        observation = { observation: observation } unless observation.is_a?(Hash)
        observation.merge(pixels: RbTorchAI.cat(render_images.map { |image| channels(image) }, 0))
      end

      def render_images = env.render_mode == 'rgbd_tuple' ? env.render : [env.render]

      def channels(image)
        return image.unsqueeze(0) if image.sizes.size == 2

        image.permute([2, 0, 1]).to(:float32) / 255.0
      end
    end

    # Przerywa epizod (truncated) po max_episode_steps krokach i pilnuje kolejności reset i step.
    class TimeLimit < Wrapper
      attr_reader :max_episode_steps, :elapsed_steps

      def initialize(env, max_episode_steps:)
        raise ArgumentError, 'max_episode_steps must be positive' unless max_episode_steps.positive?

        super(env)
        @max_episode_steps = max_episode_steps
      end

      # Reset, który zeruje licznik kroków.
      def reset(seed: nil, options: nil)
        @elapsed_steps = 0
        env.reset(seed: seed, options: options)
      end

      def step(action)
        raise ResetNeededError, 'Call reset before the first step' unless elapsed_steps
        raise ResetNeededError, 'The episode is over, call reset' if elapsed_steps >= max_episode_steps

        observation, reward, terminated, truncated, info = env.step(action)
        @elapsed_steps += 1
        [observation, reward, terminated, truncated || elapsed_steps >= max_episode_steps, info]
      end
    end
  end
end
