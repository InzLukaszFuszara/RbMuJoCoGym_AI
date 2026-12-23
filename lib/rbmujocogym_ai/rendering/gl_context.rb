# frozen_string_literal: true

module RbMuJoCoGymAI
  module Rendering
    # Kontekst OpenGL do rysowania w pamięci. Podklasy korzystają z OSMesa (procesor), EGL (karta graficzna bez
    # ekranu) i GLFW (ukryte okno).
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

      def make_current = raise(NotImplementedError, "#{self.class}#make_current")
      def close = raise(NotImplementedError, "#{self.class}#close")
    end
  end
end
