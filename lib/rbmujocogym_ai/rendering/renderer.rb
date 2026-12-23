# frozen_string_literal: true

module RbMuJoCoGymAI
  module Rendering
    # Rysuje symulację w wybranych trybach. Zasoby OpenGL tworzy przy pierwszym obrazie w danym trybie.
    #
    # Rysowana jest kopia stanu, więc znaczniki celu ani kamera nie zmieniają wyników symulacji.
    #
    # @private
    class Renderer
      attr_reader :options

      # camera: domyślne ustawienia kamery swobodnej w danym środowisku.
      def initialize(simulation, options, camera: {})
        @simulation = simulation
        @options = options
        @camera = camera.merge(options.default_camera_config.transform_keys(&:to_sym))
        @camera_id = options.camera_name ? simulation.id(:camera, options.camera_name) : options.camera_id || -1
        @data = MuJoCo.mj_make_data(simulation.model)
      end

      # Blok dostaje kopię stanu i może ją zmienić przed narysowaniem, np. ustawić znacznik celu.
      # frame_time: najkrótszy czas między klatkami w oknie.
      def render(mode, frame_time: 0.0)
        MuJoCo.mj_copy_data(@data, @simulation.model, @simulation.data)
        yield @data if block_given?
        return image.draw(@data, mode) unless mode == 'human'

        window.draw(@data, frame_time)
        nil
      end

      def close
        [@image, @window].compact.each(&:close)
        MuJoCo.mj_delete_data(@data) if @data
        @image = @window = @data = nil
      end

      private

      def image = @image ||= aim(Image.new(@simulation, options))
      def window = @window ||= aim(Window.new(@simulation, options))

      def aim(target)
        target.view.aim(@data, @camera)
        target.view.fixed_camera = @camera_id
        target
      rescue StandardError
        target.close
        raise
      end
    end
  end
end
