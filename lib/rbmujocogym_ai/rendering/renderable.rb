# frozen_string_literal: true

module RbMuJoCoGymAI
  module Rendering
    # Obraz środowiska, które ma metody simulation i dt.
    module Renderable
      # Domyślna kamera; środowiska podają własną. Pozostałe ustawienia opisuje Options.
      CAMERA = {}.freeze

      # Opcje obrazu (Options).
      def rendering = @rendering ||= Options.new

      # Nowe opcje obrazu. Zamyka okno i zasoby utworzone z poprzednimi.
      def rendering=(options)
        close_renderer
        @rendering = options
      end

      # Tryb obrazu albo nil.
      def render_mode = rendering.render_mode

      # Obraz bieżącego stanu w trybie z make albo podanym:
      #
      # * rgb_array: tensor uint8 [height, width, 3],
      # * depth_array: tensor float32 [height, width], od 0 (blisko) do 1 (daleko),
      # * rgbd_tuple: oba powyższe w tablicy,
      # * human: okno na ekranie, wynikiem jest nil.
      def render(mode = render_mode)
        raise ArgumentError, "Give render_mode to make, e.g. render_mode: 'rgb_array'" unless mode

        mode = Options.mode(mode)
        @renderer ||= Renderer.new(simulation, rendering, camera: default_camera)
        @renderer.render(mode, frame_time: dt) { |data| prepare_image(data) }
      end

      # Zwalnia obraz razem ze środowiskiem.
      def close
        close_renderer
        super
      end

      private

      def default_camera = self.class::CAMERA

      # Zmienia kopię stanu przed narysowaniem.
      def prepare_image(data); end

      def close_renderer
        @renderer&.close
        @renderer = nil
      end
    end
  end
end
