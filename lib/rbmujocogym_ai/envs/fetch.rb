# frozen_string_literal: true

module RbMuJoCoGymAI
  module Envs
    # Ramię Fetch z chwytakiem. Akcja to przesunięcie chwytaka (dx, dy, dz) i rozwarcie palców.
    class FetchEnv < RobotEnv
      # Kamera domyślna tego środowiska.
      CAMERA = { distance: 2.5, azimuth: 132.0, elevation: -14.0, lookat: [1.3, 0.75, 0.55] }.freeze
      GRIP = 'robot0:grip'
      MOCAP = 'robot0:mocap'
      OBJECT = 'object0'
      FINGERS = %w[robot0:l_gripper_finger_joint robot0:r_gripper_finger_joint].freeze
      GRIPPER_ROTATION = [1.0, 0.0, 1.0, 0.0].freeze
      MAX_DISPLACEMENT = 0.05
      BASE_QPOS = { 'robot0:slide0' => 0.405, 'robot0:slide1' => 0.48, 'robot0:slide2' => 0.0 }.freeze
      OBJECT_QPOS = { 'object0:joint' => [1.25, 0.53, 0.4, 1.0, 0.0, 0.0, 0.0] }.freeze
      private_constant :GRIP, :MOCAP, :OBJECT, :FINGERS, :GRIPPER_ROTATION, :MAX_DISPLACEMENT, :BASE_QPOS, :OBJECT_QPOS

      def initialize(model_path:, initial_qpos:, has_object:, block_gripper:, gripper_extra_height:, target_in_the_air:,
                     target_offset: [0.0, 0.0, 0.0], object_range: 0.15, target_range: 0.15,
                     distance_threshold: 0.05, reward_type: 'sparse')
        @has_object = has_object
        @block_gripper = block_gripper
        @gripper_extra_height = gripper_extra_height
        @target_in_the_air = target_in_the_air
        @target_offset = target_offset
        @object_range = object_range
        @target_range = target_range
        super(model_path: model_path, action_size: 4, initial_qpos: initial_qpos, reward_type: reward_type,
              distance_threshold: distance_threshold)
      end

      private

      def setup(initial_qpos)
        initial_qpos.each { |name, value| simulation.set_joint_qpos(name, value) }
        simulation.reset_mocap_welds
        offset = [-0.498, 0.005, -0.431 + @gripper_extra_height]
        simulation.set_mocap(MOCAP, Vec.add(offset, simulation.site_position(GRIP)), GRIPPER_ROTATION)
        simulation.step(10 * @frame_skip)
        @initial_grip = simulation.site_position(GRIP)
        @table_height = simulation.site_position(OBJECT)[2] if @has_object
      end

      def apply_action(action)
        fingers = @block_gripper ? 0.0 : action[3]
        simulation.ctrl.size.times { |index| simulation.ctrl[index] = finger_control(index, fingers) }
        move_mocap(Vec.scale(action.first(3), MAX_DISPLACEMENT))
      end

      # Siłownik pozycyjny dostaje cel względem bieżącego położenia palca.
      def finger_control(index, value)
        return value if model.actuator_biastype[index] == MuJoCo::MJBIAS_NONE

        value + simulation.qpos[model.jnt_qposadr[model.actuator_trnid.row(index)[0]]]
      end

      # Robot jest przyspawany do ciała mocap, więc podąża za jego przesunięciem.
      def move_mocap(displacement)
        simulation.mocap_welds.each do |mocap, body|
          data.mocap_pos.row(mocap).replace(Vec.add(simulation.row(simulation.xpos, body), displacement))
          data.mocap_quat.row(mocap).replace(Vec.add(simulation.row(simulation.xquat, body), GRIPPER_ROTATION))
        end
      end

      def prepare_image(data)
        super
        show_site(data, 'target0', goal)
      end

      def after_step
        return unless @block_gripper

        FINGERS.each { |name| simulation.set_joint_qpos(name, 0.0) }
        simulation.forward
      end

      def achieved_goal = simulation.site_position(@has_object ? OBJECT : GRIP)

      def observation_values
        grip = simulation.site_position(GRIP)
        grip_velocity = Vec.scale(simulation.site_velocity(GRIP).first, dt)
        positions, velocities = simulation.robot_state
        fingers = positions.last(2)
        object = @has_object ? object_values(grip, grip_velocity) : { pose: [], motion: [] }
        [*grip, *object[:pose].first(6), *fingers, *object[:pose].drop(6), *object[:motion], *grip_velocity,
         *Vec.scale(velocities.last(2), dt)]
      end

      # Położenie bezwzględne i względem chwytaka, obrót oraz prędkości przedmiotu.
      def object_values(grip, grip_velocity)
        position = simulation.site_position(OBJECT)
        rotation = Rotations.mat2euler(simulation.site_rotation(OBJECT))
        linear, angular = simulation.site_velocity(OBJECT).map { |velocity| Vec.scale(velocity, dt) }
        { pose: position + Vec.sub(position, grip) + rotation, motion: Vec.sub(linear, grip_velocity) + angular }
      end

      def reset_simulation
        simulation.reset_data
        restore_initial_state
        place_object if @has_object
        simulation.forward
        true
      end

      # Przedmiot leży na stole, co najmniej 10 cm od chwytaka.
      def place_object
        offset = [0.0, 0.0]
        offset = np_random.uniform(-@object_range, @object_range, size: 2) while Vec.norm(offset) < 0.1
        pose = simulation.joint_qpos('object0:joint')
        simulation.set_joint_qpos('object0:joint', Vec.add(@initial_grip.first(2), offset) + pose.drop(2))
      end

      def sample_goal
        goal = Vec.add(@initial_grip, np_random.uniform(-@target_range, @target_range, size: 3))
        return goal unless @has_object

        goal = Vec.add(goal, @target_offset)
        goal[2] = @table_height
        goal[2] += np_random.uniform(0.0, 0.45) if @target_in_the_air && np_random.uniform < 0.5
        goal
      end
    end

    # Chwytak ma dotrzeć do punktu w powietrzu.
    class FetchReachEnv < FetchEnv
      def initialize(reward_type: 'sparse')
        super(model_path: RbMuJoCoGymAI.asset('fetch', 'reach.xml'), reward_type: reward_type, has_object: false,
              initial_qpos: BASE_QPOS.merge('robot0:slide0' => 0.4049), block_gripper: true, gripper_extra_height: 0.2,
              target_in_the_air: true)
      end
    end

    # Robot przesuwa klocek po stole zamkniętym chwytakiem.
    class FetchPushEnv < FetchEnv
      def initialize(reward_type: 'sparse')
        super(model_path: RbMuJoCoGymAI.asset('fetch', 'push.xml'), reward_type: reward_type, has_object: true,
              initial_qpos: BASE_QPOS.merge(OBJECT_QPOS), block_gripper: true, gripper_extra_height: 0.0,
              target_in_the_air: false)
      end
    end

    # Robot uderza krążek tak, aby dojechał do celu poza zasięgiem ramienia.
    class FetchSlideEnv < FetchEnv
      INITIAL_QPOS = { 'robot0:slide0' => 0.05, 'object0:joint' => [1.7, 1.1, 0.41, 1.0, 0.0, 0.0, 0.0] }.freeze
      private_constant :INITIAL_QPOS

      def initialize(reward_type: 'sparse')
        super(model_path: RbMuJoCoGymAI.asset('fetch', 'slide.xml'), reward_type: reward_type, has_object: true,
              initial_qpos: BASE_QPOS.merge(INITIAL_QPOS), block_gripper: true, gripper_extra_height: -0.02,
              target_in_the_air: false, target_offset: [0.4, 0.0, 0.0], object_range: 0.1, target_range: 0.3)
      end
    end

    # Robot chwyta klocek i przenosi go do celu na stole albo w powietrzu.
    class FetchPickAndPlaceEnv < FetchEnv
      def initialize(reward_type: 'sparse')
        super(model_path: RbMuJoCoGymAI.asset('fetch', 'pick_and_place.xml'), reward_type: reward_type,
              has_object: true, initial_qpos: BASE_QPOS.merge(OBJECT_QPOS), block_gripper: false,
              gripper_extra_height: 0.2, target_in_the_air: true)
      end
    end
  end
end
