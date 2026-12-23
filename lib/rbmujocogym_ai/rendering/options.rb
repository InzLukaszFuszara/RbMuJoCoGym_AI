# frozen_string_literal: true

module RbMuJoCoGymAI
  # Obraz symulacji: klasyczny renderer OpenGL z MuJoCo, taki sam jak w Gymnasium.
  module Rendering
    # Dozwolone wartości `render_mode`.
    MODES = %w[rgb_array depth_array rgbd_tuple human].freeze

    # Opcje obrazu, które przyjmuje RbMuJoCoGymAI.make.
    class Options
      # Nazwy opcji obrazu przyjmowanych przez `make`.
      NAMES = %i[render_mode width height max_geom camera_id camera_name default_camera_config].freeze

      attr_reader(*NAMES)

      # Tryb obrazu jako napis; zgłasza błąd dla nieznanego.
      def self.mode(value)
        return value.to_s if MODES.include?(value.to_s)

        raise ArgumentError, "Unknown render mode #{value.inspect}, expected one of #{MODES.join(', ')}"
      end

      # width i height: rozmiar obrazu w pikselach. max_geom: największa liczba brył w scenie.
      # camera_id albo camera_name: kamera z modelu zamiast swobodnej.
      # default_camera_config: ustawienia kamery swobodnej, które zastępują domyślne: distance, azimuth, elevation,
      # lookat (3 liczby) i trackbodyid (numer ciała, za którym kamera podąża).
      def initialize(render_mode: nil, width: 480, height: 480, max_geom: 1000, camera_id: nil, camera_name: nil,
                     default_camera_config: {})
        raise ArgumentError, 'Give either camera_id or camera_name' if camera_id && camera_name
        raise ArgumentError, 'width and height must be positive' unless width.positive? && height.positive?

        @render_mode = render_mode && self.class.mode(render_mode)
        @width = width
        @height = height
        @max_geom = max_geom
        @camera_id = camera_id
        @camera_name = camera_name
        @default_camera_config = default_camera_config
      end
    end
  end
end
