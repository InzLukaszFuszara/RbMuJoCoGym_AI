# frozen_string_literal: true

module RbMuJoCoGymAI
  module Envs
    # Dłoń Shadow Hand. Akcja to 20 położeń stawów w zakresie od -1 do 1.
    class HandEnv < RobotEnv
      # Kamera domyślna tego środowiska.
      CAMERA = { distance: 0.5, azimuth: 55.0, elevation: -25.0, lookat: [1.0, 0.96, 0.14] }.freeze

      # Liczba siłowników dłoni.
      ACTIONS = 20
      # Te siłowniki poruszają dwoma stawami palca naraz.
      COUPLED_JOINTS = %w[FF MF RF LF].freeze

      # relative_control: akcja jest przesunięciem względem bieżącego położenia, a nie środka zakresu.
      def initialize(relative_control: false, **options)
        @relative_control = relative_control
        super(action_size: ACTIONS, **options)
      end

      private

      def apply_action(action)
        ranges = control_ranges
        centers = @relative_control ? joint_centers : ranges.map { |low, high| (high + low) / 2.0 }
        simulation.ctrl.replace(action.zip(centers, ranges).map do |value, center, (low, high)|
          (center + (value * ((high - low) / 2.0))).clamp(low, high)
        end)
      end

      def control_ranges = @control_ranges ||= model.actuator_ctrlrange.to_a.each_slice(2).to_a

      def joint_centers
        simulation.names(:actuator).map do |actuator|
          joint = actuator.sub(':A_', ':')
          center = simulation.joint_qpos(joint).first
          finger = joint[/\Arobot0:(\w\w)J1\z/, 1]
          COUPLED_JOINTS.include?(finger) ? center + simulation.joint_qpos("robot0:#{finger}J0").first : center
        end
      end
    end
  end
end
