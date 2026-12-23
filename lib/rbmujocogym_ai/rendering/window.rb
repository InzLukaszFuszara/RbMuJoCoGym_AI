# frozen_string_literal: true

module RbMuJoCoGymAI
  module Rendering
    # Okno z obrazem na żywo. Lewy przycisk myszy obraca kamerę, prawy ją przesuwa, kółko przybliża.
    # Tab przełącza kamery modelu, a Esc zamyka okno.
    #
    # @private
    class Window
      ZOOM_STEP = 0.05

      attr_reader :view

      def initialize(simulation, options)
        @cameras = simulation.model.ncam
        @context = GLFWContext.new(options.width, options.height, visible: true)
        @view = View.new(simulation, @context, framebuffer: MuJoCo::MJFB_WINDOW, max_geom: options.max_geom)
        # Obrót kółka w górę przybliża. Obiekt musi istnieć tak długo jak okno, bo wywołuje go GLFW.
        @scroll = proc { |_window, _x, y| view.move_camera(MuJoCo::MJMOUSE_ZOOM, 0.0, ZOOM_STEP * y) }
        GLFW.on_scroll(@context.window, @scroll)
        GLFW.input_mode(@context.window, GLFW::STICKY_KEYS, 1)
        @cursor = GLFW.cursor(@context.window)
      end

      # Rysuje klatkę i czeka tak, aby kolejne klatki dzieliło co najmniej frame_time sekund.
      # Po zamknięciu okna nic nie robi.
      def draw(data, frame_time)
        return if closed?

        view.draw(data, View.viewport(*GLFW.framebuffer_size(@context.window)))
        GLFW.swap(@context.window)
        GLFW.poll
        steer
        wait(frame_time)
        close if GLFW.closing(@context.window) == 1 || pressed?(GLFW::KEY_ESCAPE)
      end

      def closed? = @context.window.nil?
      def close = view.close

      private

      def pressed?(key) = GLFW.key(@context.window, key) == GLFW::PRESS

      def steer
        tab = pressed?(GLFW::KEY_TAB)
        next_camera if tab && !@tab
        @tab = tab
        previous = @cursor
        @cursor = GLFW.cursor(@context.window)
        action = mouse_action or return
        # Przesunięcie myszy liczone jest jako część wysokości okna.
        height = GLFW.window_size(@context.window).last.to_f
        horizontal, vertical = Vec.scale(Vec.sub(@cursor, previous), 1.0 / height)
        view.move_camera(action.first, horizontal, 0.0)
        view.move_camera(action.last, 0.0, vertical)
      end

      def mouse_action
        if GLFW.mouse_button(@context.window, GLFW::BUTTON_LEFT) == GLFW::PRESS
          [MuJoCo::MJMOUSE_ROTATE_H, MuJoCo::MJMOUSE_ROTATE_V]
        elsif GLFW.mouse_button(@context.window, GLFW::BUTTON_RIGHT) == GLFW::PRESS
          [MuJoCo::MJMOUSE_MOVE_H, MuJoCo::MJMOUSE_MOVE_V]
        end
      end

      def next_camera
        id = view.camera.fixedcamid + 1
        view.fixed_camera = id < @cameras ? id : -1
      end

      def wait(frame_time)
        now = Process.clock_gettime(Process::CLOCK_MONOTONIC)
        delay = (@next_frame || now) - now
        sleep(delay) if delay.positive?
        @next_frame = [@next_frame || now, now].max + frame_time
      end
    end
  end
end
