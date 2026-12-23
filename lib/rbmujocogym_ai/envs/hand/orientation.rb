# frozen_string_literal: true

module RbMuJoCoGymAI
  module Envs
    # Losowanie obrotów przedmiotu dla zadań z dłonią. Kwaterniony są tablicami.
    #
    # @private
    module Orientation
      Z_AXIS = [0.0, 0.0, 1.0].freeze

      module_function

      # Obrót dla trybu 'z' (wokół osi pionowej), 'parallel' (także na inną ścianę) albo dowolny.
      def sample(mode, np_random)
        angle = np_random.uniform(-Math::PI, Math::PI)
        axis = %w[z parallel].include?(mode) ? Z_AXIS : np_random.uniform(-1.0, 1.0, size: 3)
        quat = Rotations.angle_axis2quat(angle, axis)
        return quat unless mode == 'parallel'

        faces = Rotations.parallel_rotations
        Rotations.quat_mul(quat, Rotations.euler2quat(faces[np_random.integers(faces.size)]))
      end
    end
  end
end
