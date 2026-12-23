# frozen_string_literal: true

module RbMuJoCoGymAI
  module Rendering
    # Scena, kamera i zasoby OpenGL jednego widoku symulacji.
    #
    # @private
    class View
      attr_reader :camera, :scene, :resources

      # framebuffer: MuJoCo::MJFB_OFFSCREEN (pamięć) lub MuJoCo::MJFB_WINDOW (okno).
      def initialize(simulation, context, framebuffer:, max_geom: 1000)
        @simulation = simulation
        @model = simulation.model
        @context = context
        context.claim
        context.make_current
        @option = MuJoCo::MjvOption.new.tap { |option| MuJoCo.mjv_default_option(option) }
        @scene = MuJoCo::MjvScene.new.tap { |scene| MuJoCo.mjv_default_scene(scene) }
        MuJoCo.mjv_make_scene(@model, scene, max_geom)
        @resources = MuJoCo::MjrContext.new.tap { |resources| MuJoCo.mjr_default_context(resources) }
        MuJoCo.mjr_make_context(@model, resources, MuJoCo::MJFONTSCALE_150)
        MuJoCo.mjr_set_buffer(framebuffer, resources)
        @camera = MuJoCo::MjvCamera.new.tap { |camera| MuJoCo.mjv_default_camera(camera) }
      end

      # Kamera swobodna patrzy na środek modelu, chyba że config mówi inaczej.
      def aim(data, config)
        points = data.geom_xpos.to_a.each_slice(3).to_a.transpose
        camera.lookat.replace(points.map { |values| median(values) })
        camera.distance = @model.stat.extent
        config.each { |name, value| set_camera(name, value) }
      end

      # Kamera zapisana w modelu; -1 to kamera swobodna.
      def fixed_camera=(id)
        unless (-1...@model.ncam).cover?(id)
          raise ArgumentError, "The model has #{@model.ncam} cameras, there is no camera #{id}"
        end

        free = camera.trackbodyid.negative? ? MuJoCo::MJCAMERA_FREE : MuJoCo::MJCAMERA_TRACKING
        camera.type = id == -1 ? free : MuJoCo::MJCAMERA_FIXED
        camera.fixedcamid = id
      end

      def draw(data, viewport)
        @context.make_current
        MuJoCo.mjv_update_scene(@model, data, @option, nil, camera, MuJoCo::MJCAT_ALL, scene)
        MuJoCo.mjr_render(viewport, scene, resources)
      end

      def move_camera(action, horizontal, vertical)
        MuJoCo.mjv_move_camera(@model, action, horizontal, vertical, camera)
      end

      def close
        return unless @context

        @context.make_current
        MuJoCo.mjr_free_context(resources)
        MuJoCo.mjv_free_scene(scene)
        @context.close
        @context = nil
      end

      def self.viewport(width, height)
        MuJoCo::MjrRect.new.tap do |viewport|
          viewport.left = 0
          viewport.bottom = 0
          viewport.width = width
          viewport.height = height
        end
      end

      private

      def set_camera(name, value)
        case name.to_sym
        when :lookat then camera.lookat.replace(value.map(&:to_f))
        when :distance, :azimuth, :elevation, :trackbodyid then camera.public_send(:"#{name}=", value)
        else raise ArgumentError, "Unknown camera setting #{name}"
        end
      end

      def median(values)
        values = values.sort
        middle = values.size / 2
        values.size.odd? ? values[middle] : (values[middle - 1] + values[middle]) / 2.0
      end
    end
  end
end
