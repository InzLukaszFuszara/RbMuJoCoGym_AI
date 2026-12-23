# frozen_string_literal: true

module RbMuJoCoGymAI
  module Envs
    # Dłoń obraca i przesuwa trzymany przedmiot. Cel to położenie (3 liczby) i kwaternion (4 liczby).
    class HandManipulateEnv < HandEnv
      OBJECT = 'object:joint'
      TARGET = 'target:joint'
      TOUCH_COLOR = [1.0, 0.0, 0.0, 0.5].freeze
      NO_TOUCH_COLOR = [0.0, 0.5, 0.0, 0.2].freeze
      TARGET_RANGE = [[-0.04, -0.06, 0.0], [0.04, 0.02, 0.06]].freeze
      private_constant :OBJECT, :TARGET, :TOUCH_COLOR, :NO_TOUCH_COLOR, :TARGET_RANGE

      # Dozwolone wartości `target_position`.
      POSITIONS = %w[ignore fixed random].freeze

      # Dozwolone wartości `target_rotation`.
      ROTATIONS = %w[ignore fixed xyz z parallel].freeze

      # Dozwolone wartości `touch_get_obs`.
      TOUCH_MODES = [nil, 'sensordata', 'boolean', 'log'].freeze

      attr_reader :rotation_threshold

      # target_position i target_rotation: co jest celem, np. 'ignore' i 'z' to sam obrót wokół osi pionowej.
      # touch_get_obs: odczyty 92 czujników dotyku w obserwacji ('sensordata', 'boolean', 'log') albo nil.
      def initialize(object:, target_position: 'random', target_rotation: 'xyz', touch_get_obs: nil,
                     rotation_threshold: 0.1, distance_threshold: 0.01, randomize_initial_position: true,
                     randomize_initial_rotation: true, ignore_z_target_rotation: false, reward_type: 'sparse',
                     relative_control: false)
        @target_position = option(target_position, POSITIONS)
        @target_rotation = option(target_rotation, ROTATIONS)
        @touch_mode = option(touch_get_obs, TOUCH_MODES)
        @rotation_threshold = rotation_threshold
        @randomize_position = randomize_initial_position
        @randomize_rotation = randomize_initial_rotation
        @ignore_z = ignore_z_target_rotation
        file = "manipulate_#{object}#{'_touch_sensors' if touch_get_obs}.xml"
        super(model_path: RbMuJoCoGymAI.asset('hand', file), initial_qpos: {}, reward_type: reward_type,
              distance_threshold: distance_threshold, relative_control: relative_control)
      end

      # Nagroda rzadka (-1 albo 0) lub gęsta: ujemny błąd położenia razy 10 i obrotu.
      def compute_reward(achieved_goal, desired_goal, _info = {})
        position, rotation = goal_errors(achieved_goal, desired_goal)
        return -((position * 10.0) + rotation) unless sparse?

        Tensors.number(within(position, rotation)) - 1.0
      end

      def success?(achieved_goal, desired_goal) = within(*goal_errors(achieved_goal, desired_goal))

      # Błąd położenia w metrach i kąt do celu w radianach. Składnik, który nie jest celem, wynosi zero.
      # Dla wsadu [n, 7] oba są tensorami [n].
      def goal_errors(achieved_goal, desired_goal)
        achieved, desired = Tensors.pair(achieved_goal, desired_goal).map { |goal| split_goal(goal) }
        zero = achieved.first.is_a?(Array) ? 0.0 : RbTorchAI.zeros_like(achieved.first.select(-1, 0))
        [@target_position == 'ignore' ? zero : Tensors.distance(achieved.first, desired.first),
         @target_rotation == 'ignore' ? zero : rotation_error(achieved.last, desired.last)]
      end

      private

      def option(value, allowed)
        value = value&.to_s
        allowed.include?(value) ? value : raise(ArgumentError, "Expected one of #{allowed.inspect}, got #{value}")
      end

      def within(position, rotation) = (position < distance_threshold) & (rotation < rotation_threshold)

      def split_goal(goal)
        size = goal.is_a?(Array) ? goal.size : goal.sizes.last
        raise ArgumentError, "Goals need 7 values, got #{size}" unless size == 7

        goal.is_a?(Array) ? [goal.first(3), goal.last(4)] : [goal.narrow(-1, 0, 3), goal.narrow(-1, 3, 4)]
      end

      # Kąt między obrotami wynika z iloczynu skalarnego kwaternionów.
      def rotation_error(achieved, desired)
        achieved = align_z(achieved, desired) if @ignore_z
        return 2.0 * Math.acos(Vec.dot(achieved, desired).clamp(-1.0, 1.0)) if achieved.is_a?(Array)

        (achieved * desired).sum([-1]).clamp(-1.0, 1.0).acos * 2.0
      end

      # Długopis wygląda tak samo po obrocie wokół własnej osi, więc ten kąt nie liczy się do błędu.
      def align_z(achieved, desired)
        angles = Rotations.quat2euler(achieved)
        target = Rotations.quat2euler(desired)
        return Rotations.euler2quat([*angles.first(2), target.last]) if angles.is_a?(Array)

        Rotations.euler2quat(RbTorchAI.cat([angles.narrow(-1, 0, 2), target.narrow(-1, 2, 1)], -1))
      end

      def achieved_goal = simulation.joint_qpos(OBJECT)

      def observation_values
        simulation.robot_state.flatten + simulation.joint_qvel(OBJECT) + achieved_goal + touch_values
      end

      # Przezroczysta kopia przedmiotu w położeniu docelowym i czujniki dotyku: czerwone, gdy coś ich dotyka.
      def prepare_image(data)
        # Położenie nie jest celem, więc kopia stoi obok i nie zasłania przedmiotu.
        position = @target_position == 'ignore' ? Vec.add(goal.first(3), [0.15, 0.0, 0.0]) : goal.first(3)
        simulation.qpos_range(TARGET).zip(position + goal.last(4)) { |index, value| data.qpos[index] = value }
        simulation.qvel_range(TARGET).each { |index| data.qvel[index] = 0.0 }
        super
        color_touch_sensors(data) if @touch_mode
      end

      def color_touch_sensors(data)
        @touch_sites ||= touch_sensors.map { |index| model.sensor_objid[index] }
        touch_sensors.zip(@touch_sites) do |sensor, site|
          model.site_rgba.row(site).replace(data.sensordata[sensor].zero? ? NO_TOUCH_COLOR : TOUCH_COLOR)
        end
      end

      def touch_values
        return [] unless @touch_mode

        values = touch_sensors.map { |index| simulation.sensordata[index] }
        case @touch_mode
        when 'boolean' then values.map { |value| value.positive? ? 1.0 : 0.0 }
        when 'log' then values.map { |value| Math.log(value + 1.0) }
        else values
        end
      end

      def touch_sensors
        @touch_sensors ||= simulation.names(:sensor).select { |name| name.include?('robot0:TS_') }
                                     .map { |name| simulation.id(:sensor, name) }
      end

      # Zwraca false, gdy po ustabilizowaniu przedmiot nie leży na dłoni.
      def reset_simulation
        restore_initial_state
        simulation.forward
        simulation.set_joint_qpos(OBJECT, initial_pose)
        10.times do
          apply_action(Array.new(ACTIONS, 0.0))
          simulation.step(@frame_skip)
        end
        simulation.forward
        simulation.site_position('object:center')[2] > 0.04
      end

      def initial_pose
        pose = achieved_goal
        position = pose.first(3)
        rotation = pose.last(4)
        if @randomize_rotation && @target_rotation != 'fixed'
          rotation = Rotations.quat_mul(rotation, Orientation.sample(@target_rotation, np_random))
        end
        if @randomize_position && @target_position != 'fixed'
          position = Vec.add(position, np_random.normal(0.0, 0.005, size: 3))
        end
        position + Vec.normalize(rotation)
      end

      def sample_goal
        pose = achieved_goal
        position = pose.first(3)
        position = Vec.add(position, np_random.uniform(*TARGET_RANGE)) if @target_position == 'random'
        keep = %w[ignore fixed].include?(@target_rotation)
        position + Vec.normalize(keep ? pose.last(4) : Orientation.sample(@target_rotation, np_random))
      end
    end

    # Klocek z literami na ścianach.
    class HandBlockEnv < HandManipulateEnv
      def initialize(**options) = super(object: 'block', **options)
    end

    # Jajko: bez ścian, na których mogłoby się oprzeć.
    class HandEggEnv < HandManipulateEnv
      def initialize(**options) = super(object: 'egg', **options)
    end

    # Długopis. Obrót wokół jego osi nie ma znaczenia.
    class HandPenEnv < HandManipulateEnv
      def initialize(**options)
        super(object: 'pen', randomize_initial_rotation: false, ignore_z_target_rotation: true,
              distance_threshold: 0.05, **options)
      end
    end
  end
end
