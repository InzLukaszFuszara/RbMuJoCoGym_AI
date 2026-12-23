# frozen_string_literal: true

module RbMuJoCoGymAI
  module Rendering
    # Kontekst OpenGL do rysowania w pamięci. Podklasy korzystają z OSMesa (procesor), EGL (karta graficzna bez
    # ekranu) i GLFW (ukryte okno).
    #
    # @private
    class GLContext
      BACKENDS = { 'egl' => :EGLContext, 'glfw' => :GLFWContext, 'osmesa' => :OSMesaContext }.freeze

      # Zmienna MUJOCO_GL wybiera bibliotekę. Bez niej używana jest pierwsza, która działa.
      def self.create(width, height, backend: ENV.fetch('MUJOCO_GL', nil))
        return named(backend).new(width, height) unless backend.to_s.empty?

        errors = BACKENDS.keys.map do |name|
          return named(name).new(width, height)
        rescue RenderingError => e
          "#{name}: #{e.message}"
        end
        raise RenderingError, "No OpenGL library works. #{errors.join('; ')}"
      end

      def self.named(backend)
        name = BACKENDS.fetch(backend.to_s.downcase) do
          raise RenderingError, "MUJOCO_GL must be one of #{BACKENDS.keys.join(', ')}, got #{backend.inspect}"
        end
        Rendering.const_get(name)
      end
      private_class_method :named

      # Wczytuje bibliotekę do modułu FFI dopiero przy pierwszym użyciu.
      def self.load_library(library, names)
        library.ffi_lib(names)
      rescue LoadError
        raise RenderingError, "Library #{names.first} is not installed"
      end

      class << self
        # Czy MuJoCo w tym procesie wczytało funkcje OpenGL z OSMesa; nil przed pierwszym obrazem.
        attr_accessor :software
      end

      # MuJoCo wczytuje funkcje OpenGL raz na proces i samo czyta MUJOCO_GL, aby wybrać między OSMesa a sterownikiem.
      # Zły wybór kończy cały program, dlatego zmienna musi zgadzać się z kontekstem, a mieszanie jest błędem.
      def claim
        if GLContext.software.nil?
          GLContext.software = software?
          ENV['MUJOCO_GL'] = software? ? 'osmesa' : 'glfw' if software? != (ENV.fetch('MUJOCO_GL', nil) == 'osmesa')
        elsif GLContext.software != software?
          close
          raise RenderingError, 'OSMesa cannot be used with EGL, GLFW or a window in the same process'
        end
      end

      def software? = false
      def make_current = raise(NotImplementedError, "#{self.class}#make_current")
      def close = raise(NotImplementedError, "#{self.class}#close")
    end
  end
end
