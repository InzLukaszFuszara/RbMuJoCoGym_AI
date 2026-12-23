# frozen_string_literal: true

require 'rbmujocogym_ai'

module RbMuJoCoGymAI
  # Opcjonalna warstwa ROS 2. Wczytuje ją osobne: require 'rbmujocogym_ai/ros2'.
  #
  # Korzysta z gema rbros2, którego rbmujocogym_ai nie instaluje. Zmienna RBROS2_BACKEND=emulator wybiera gem
  # rbros2_emulator, który nie wymaga instalacji ROS 2.
  module Ros2
    # Dozwolone wartości `RBMUJOCOGYM_ROS2` i ładowane biblioteki.
    BACKENDS = { 'ros2' => 'rbros2', 'emulator' => 'rbros2_emulator/drop_in' }.freeze

    module_function

    # Wczytuje moduł RbROS2, jeśli program jeszcze tego nie zrobił.
    def load_backend(name = ENV.fetch('RBROS2_BACKEND', 'ros2'))
      return if defined?(::RbROS2)

      library = BACKENDS.fetch(name) do
        raise ArgumentError, "RBROS2_BACKEND must be #{BACKENDS.keys.join(' or ')}, got #{name}"
      end
      require_library(library)
    end

    def require_library(library)
      require library
    rescue LoadError => e
      raise unless e.path == library

      raise LoadError, "The ROS 2 layer needs the gem #{library.split('/').first}. " \
                       'Without ROS 2 install rbros2_emulator and set RBROS2_BACKEND=emulator'
    end
    private_class_method :require_library
  end

  Ros2.load_backend
end

require_relative 'ros2/sim_clock'
require_relative 'ros2/camera'
require_relative 'ros2/env_node'
