# frozen_string_literal: true

module RbMuJoCoGymAI
  module Rendering
    # Funkcje biblioteki EGL i ekran wirtualny wspólny dla wszystkich kontekstów.
    #
    # @private
    module EGL
      extend FFI::Library

      NAMES = %w[libEGL.so.1 EGL].freeze
      PLATFORM_DEVICE = 0x313F
      OPENGL_API = 0x30A2
      MAX_DEVICES = 32
      # Po 8 bitów na kolor i przezroczystość, 24 na głębię, 8 na szablon; bufor RGB poza ekranem dla OpenGL.
      ATTRIBUTES = [0x3024, 8, 0x3023, 8, 0x3022, 8, 0x3021, 8, 0x3025, 24, 0x3026, 8, 0x303F, 0x308E, 0x3033, 1,
                    0x3040, 8, 0x3038].freeze

      class << self
        def display = @display ||= open_display

        # Konfiguracja bufora obrazu.
        def config
          @config ||= begin
            attributes = FFI::MemoryPointer.new(:int, ATTRIBUTES.size).write_array_of_int(ATTRIBUTES)
            configs = FFI::MemoryPointer.new(:pointer)
            count = FFI::MemoryPointer.new(:int)
            unless choose_config(display, attributes, configs, 1, count) && count.read_int.positive?
              raise RenderingError, 'EGL has no suitable framebuffer configuration'
            end

            configs.read_pointer
          end
        end

        private

        def open_display
          attach
          candidates.each do |device|
            display = @platform_display.call(PLATFORM_DEVICE, device, nil)
            return display if !display.null? && start(display, nil, nil)
          end
          raise RenderingError, 'EGL has no working device'
        end

        def attach
          return if @platform_display

          GLContext.load_library(self, NAMES)
          attach_function :address, :eglGetProcAddress, %i[string], :pointer
          attach_function :start, :eglInitialize, %i[pointer pointer pointer], :bool
          attach_function :choose_config, :eglChooseConfig, %i[pointer pointer pointer int pointer], :bool
          attach_function :bind_api, :eglBindAPI, %i[uint], :bool
          attach_function :create, :eglCreateContext, %i[pointer pointer pointer pointer], :pointer
          attach_function :make_current, :eglMakeCurrent, %i[pointer pointer pointer pointer], :bool
          attach_function :current, :eglGetCurrentContext, [], :pointer
          attach_function :destroy, :eglDestroyContext, %i[pointer pointer], :bool
          @query_devices = extension('eglQueryDevicesEXT', %i[int pointer pointer], :bool)
          @platform_display = extension('eglGetPlatformDisplayEXT', %i[uint pointer pointer], :pointer)
        end

        def extension(name, arguments, result)
          function = address(name)
          raise RenderingError, "EGL has no function #{name}" if function.null?

          FFI::Function.new(result, arguments, function)
        end

        # Urządzenia po kolei albo tylko to o numerze MUJOCO_EGL_DEVICE_ID.
        def candidates
          devices = FFI::MemoryPointer.new(:pointer, MAX_DEVICES)
          count = FFI::MemoryPointer.new(:int)
          raise RenderingError, 'EGL cannot list devices' unless @query_devices.call(MAX_DEVICES, devices, count)

          found = devices.read_array_of_pointer(count.read_int)
          return found unless (selected = ENV.fetch('MUJOCO_EGL_DEVICE_ID', nil))

          number = Integer(selected, exception: false)
          return [found[number]] if number && (0...found.size).cover?(number)

          raise RenderingError, "MUJOCO_EGL_DEVICE_ID must be between 0 and #{found.size - 1}, got #{selected}"
        end
      end
    end

    # Rysowanie bez ekranu, na karcie graficznej, jeśli jest jej sterownik.
    #
    # @private
    class EGLContext < GLContext
      # MuJoCo tworzy własny bufor obrazu, więc rozmiar nie jest tu potrzebny.
      def initialize(_width, _height)
        super()
        @display = EGL.display
        EGL.bind_api(EGL::OPENGL_API)
        @context = EGL.create(@display, EGL.config, nil, nil)
        raise RenderingError, 'Cannot create an EGL context' if @context.null?
      end

      def make_current
        # Wybór OpenGL dotyczy wątku, a wątek może być inny niż w initialize.
        EGL.bind_api(EGL::OPENGL_API)
        return if EGL.make_current(@display, nil, nil, @context)

        raise RenderingError, 'Cannot make the EGL context current, is it used by another thread?'
      end

      def close
        return unless @context

        EGL.make_current(@display, nil, nil, nil) if EGL.current == @context
        EGL.destroy(@display, @context)
        @context = nil
      end
    end
  end
end
