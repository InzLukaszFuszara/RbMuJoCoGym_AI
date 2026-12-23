# frozen_string_literal: true

module RbMuJoCoGymAI
  module TorchRL
    # Metody render i render_shape, z których korzysta RbTorchRLAI::Envs::PixelRenderTransform, np. przy nagrywaniu
    # filmów przez RbTorchRLAI::Record::VideoRecorder. Klasa definiuje picture_sources: środowiska do narysowania.
    module Pictures
      # Kolory [*batch_size, wysokość, szerokość, 3] typu uint8.
      def render(_dict)
        render_shape
        images = picture_sources.map { |env| Array(env.render).first }
        image = batch_size.empty? ? images.first : RbTorchAI.stack(images, 0)
        image.to(device: device)
      end

      # Rozmiar jednego obrazu: [wysokość, szerokość, 3].
      def render_shape
        env = picture_sources.first
        unless %w[rgb_array rgbd_tuple].include?(env.render_mode)
          raise ArgumentError, "Rendering needs render_mode rgb_array or rgbd_tuple, got #{env.render_mode.inspect}"
        end

        [env.rendering.height, env.rendering.width, 3]
      end
    end
    private_constant :Pictures
  end
end
