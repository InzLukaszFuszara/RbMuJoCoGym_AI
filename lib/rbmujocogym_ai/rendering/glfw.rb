# frozen_string_literal: true

module RbMuJoCoGymAI
  module Rendering
    # Funkcje biblioteki GLFW, która otwiera okna. Potrzebuje ekranu.
    #
    # @private
    module GLFW
      extend FFI::Library

      NAMES = %w[libglfw.so.3 libglfw.3.dylib glfw3 glfw].freeze
      VISIBLE = 0x00020004
      # Krótkie naciśnięcie między klatkami jest widoczne w następnym odczycie.
      STICKY_KEYS = 0x00033002
      PRESS = 1
      KEY_ESCAPE = 256
      KEY_TAB = 258
      BUTTON_LEFT = 0
      BUTTON_RIGHT = 1

      class << self
        def load
          unless @attached
            GLContext.load_library(self, NAMES)
            attach
            @attached = true
          end
          raise RenderingError, 'GLFW cannot start, is there a display?' unless start == 1
        end

        # Rozmiar bufora obrazu; na ekranach o dużej gęstości jest większy niż rozmiar okna.
        def framebuffer_size(window) = pair(:int) { |first, second| read_framebuffer_size(window, first, second) }
        def window_size(window) = pair(:int) { |first, second| read_window_size(window, first, second) }
        def cursor(window) = pair(:double) { |first, second| read_cursor(window, first, second) }

        private

        def attach
          callback :scroll_callback, %i[pointer double double], :void
          attach_function :start, :glfwInit, [], :int
          attach_function :hint, :glfwWindowHint, %i[int int], :void
          attach_function :create, :glfwCreateWindow, %i[int int string pointer pointer], :pointer
          attach_function :destroy, :glfwDestroyWindow, %i[pointer], :void
          attach_function :make_current, :glfwMakeContextCurrent, %i[pointer], :void
          attach_function :current, :glfwGetCurrentContext, [], :pointer
          attach_window_functions
        end

        def attach_window_functions
          attach_function :swap, :glfwSwapBuffers, %i[pointer], :void
          attach_function :poll, :glfwPollEvents, [], :void
          attach_function :closing, :glfwWindowShouldClose, %i[pointer], :int
          attach_function :read_framebuffer_size, :glfwGetFramebufferSize, %i[pointer pointer pointer], :void
          attach_function :read_window_size, :glfwGetWindowSize, %i[pointer pointer pointer], :void
          attach_function :read_cursor, :glfwGetCursorPos, %i[pointer pointer pointer], :void
          attach_function :mouse_button, :glfwGetMouseButton, %i[pointer int], :int
          attach_function :input_mode, :glfwSetInputMode, %i[pointer int int], :void
          attach_function :key, :glfwGetKey, %i[pointer int], :int
          attach_function :on_scroll, :glfwSetScrollCallback, %i[pointer scroll_callback], :pointer
        end

        def pair(type)
          values = Array.new(2) { FFI::MemoryPointer.new(type) }
          yield(*values)
          values.map { |value| value.get(type, 0) }
        end
      end
    end

    # Okno GLFW, domyślnie ukryte.
    #
    # @private
    class GLFWContext < GLContext
      attr_reader :window

      def initialize(width, height, visible: false, title: 'RbMuJoCoGym_AI')
        super()
        GLFW.load
        GLFW.hint(GLFW::VISIBLE, visible ? 1 : 0)
        @window = GLFW.create(width, height, title, nil, nil)
        raise RenderingError, 'Cannot create a GLFW window' if @window.null?
      end

      def make_current = GLFW.make_current(window)

      def close
        return unless window

        GLFW.make_current(nil) if GLFW.current == window
        GLFW.destroy(window)
        @window = nil
      end
    end
  end
end
