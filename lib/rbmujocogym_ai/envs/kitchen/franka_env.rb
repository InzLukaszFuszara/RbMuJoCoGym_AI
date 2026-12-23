# frozen_string_literal: true

module RbMuJoCoGymAI
  module Envs
    # Ramię Franka Panda sterowane prędkościami dziewięciu stawów. Odczyty stawów zawierają szum czujników.
    class FrankaEnv < MujocoEnv
      # Liczba stawów robota razem z palcami chwytaka.
      JOINTS = 9
      MAX_VELOCITY = 2.0
      LIMITS = %w[pos_bound vel_bound pos_noise_amp vel_noise_amp].freeze
      private_constant :MAX_VELOCITY, :LIMITS

      # Amplitudy szumu położeń i prędkości wszystkich stawów modelu.
      attr_reader :position_noise, :velocity_noise

      def initialize(model_path: RbMuJoCoGymAI.asset('kitchen_franka', 'kitchen_assets', 'kitchen_env_model.xml'),
                     robot_noise_ratio: 0.01)
        super(model_path, frame_skip: 40, observation_size: 2 * JOINTS)
        @robot_noise_ratio = robot_noise_ratio
        @position_bounds, @velocity_bounds, position_noise, velocity_noise = read_limits
        @position_noise = position_noise.flatten
        @velocity_noise = velocity_noise.flatten
        @action_space = Spaces::Box.new(-1.0, 1.0, shape: [JOINTS])
      end

      # Akcja to prędkości stawów, ograniczone do dozwolonych położeń. Nagrodę liczy KitchenEnv.
      def advance(action)
        simulate(feasible_control(Vec.scale(Vec.clip(action_values(action), -1.0, 1.0), MAX_VELOCITY)))
        [0.0, false, false, {}]
      end

      # Wartości z dodanym szumem jednostajnym o podanych amplitudach.
      def noisy(values, amplitudes, ratio)
        noise = np_random.uniform(-1.0, 1.0, size: values.size)
        values.each_index.map { |index| values[index] + (ratio * amplitudes[index] * noise[index]) }
      end

      private

      # Każdy odczyt losuje nowy szum. Następny krok liczy cel od ostatnio odczytanych położeń.
      def observation_values
        positions, velocities = simulation.robot_state
        @last_positions = noisy(positions, position_noise, @robot_noise_ratio)
        @last_positions + noisy(velocities, velocity_noise, @robot_noise_ratio)
      end

      def feasible_control(velocities)
        observation_values unless @last_positions
        velocities.each_index.map do |index|
          velocity = velocities[index].clamp(*@velocity_bounds[index])
          (@last_positions[index] + (velocity * dt)).clamp(*@position_bounds[index])
        end
      end

      def read_limits
        xml = File.read(RbMuJoCoGymAI.asset('kitchen_franka', 'franka_assets', 'franka_config.xml'))
        joints = Array.new(model.nv) do |index|
          xml[/<qpos#{index}\s[^>]*>/] or raise ModelError, "franka_config.xml has no joint #{index}"
        end
        LIMITS.map { |name| joints.map { |joint| joint[/#{name}\s*=\s*['"]([^'"]*)/, 1].split.map(&:to_f) } }
      end
    end
  end
end
