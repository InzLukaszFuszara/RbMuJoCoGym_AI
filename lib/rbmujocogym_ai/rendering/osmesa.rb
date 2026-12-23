# frozen_string_literal: true

module RbMuJoCoGymAI
  module Rendering
    # Funkcje biblioteki OSMesa.
    #
    # @private
    module OSMesa
      extend FFI::Library

      NAMES = %w[libOSMesa.so.8 libOSMesa.so.6 OSMesa].freeze
      RGBA = 0x1908
      UNSIGNED_BYTE = 0x1401

      def self.load
        return if @loaded

        # MuJoCo szuka funkcji OSMesa wśród symboli globalnych, gdy w procesie jest też EGL albo GLFW.
        ffi_lib_flags :now, :global
        GLContext.load_library(self, NAMES)
        attach_function :create, :OSMesaCreateContextExt, %i[int int int int pointer], :pointer
        attach_function :make_current, :OSMesaMakeCurrent, %i[pointer pointer int int int], :bool
        attach_function :destroy, :OSMesaDestroyContext, %i[pointer], :void
        @loaded = true
      end
    end

    # Rysowanie na procesorze, bez karty graficznej i ekranu.
    #
    # @private
    class OSMesaContext < GLContext
      def initialize(width, height)
        super()
        OSMesa.load
        @size = [width, height]
        @pixels = FFI::MemoryPointer.new(:uint8, width * height * 4)
        # Bity głębi, szablonu i bufora akumulacji.
        @context = OSMesa.create(OSMesa::RGBA, 24, 8, 8, nil)
        raise RenderingError, 'Cannot create an OSMesa context' if @context.null?
      end

      def software? = true

      def make_current
        return if OSMesa.make_current(@context, @pixels, OSMesa::UNSIGNED_BYTE, *@size)

        raise RenderingError, 'Cannot make the OSMesa context current'
      end

      def close
        OSMesa.destroy(@context) if @context
        @context = nil
      end
    end
  end
end
