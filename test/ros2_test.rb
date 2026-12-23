# frozen_string_literal: true

require 'test_helper'

# Testy używają emulatora, chyba że RBROS2_BACKEND wskazuje ros2.
if RUBY_VERSION >= '3.2'
  ENV['RBROS2_BACKEND'] ||= 'emulator'
  require 'rbmujocogym_ai/ros2'

  class Ros2Test < GymTest
    ARRAY = RbMuJoCoGymAI::Ros2::EnvNode::ARRAY

    def setup
      RbROS2.init
      @client = RbROS2::Node.new('client')
      @received = Hash.new { |hash, key| hash[key] = [] }
      @subscriptions = []
      @executor = RbROS2::Executors::SingleThreadedExecutor.new
      @executor.add_node(@client)
    end

    def teardown
      @server&.env&.close
      RbROS2.shutdown
    end

    def test_step
      start('FetchReach-v4')
      listen(ARRAY, 'observation', 'achieved_goal', 'desired_goal')
      listen('std_msgs/msg/Float64', 'reward')
      listen('std_msgs/msg/Bool', 'terminated', 'truncated', 'success')
      joints = []
      @subscriptions << @client.create_subscription('sensor_msgs/msg/JointState', '/joint_states', 10) do |m|
        joints << m
      end
      act([1.0, 0.0, 0.0, 0.0])
      assert_equal([10, 3, 3], %w[observation achieved_goal desired_goal].map { |topic| @received[topic].last.size })
      assert_equal [[-1.0], [false], [false], [false]],
                   @received.values_at('reward', 'terminated', 'truncated', 'success')
      assert_equal joints.last.name.size, joints.last.position.size
      assert_includes joints.last.name, 'robot0:r_gripper_finger_joint'
    end

    def test_wrong_action_is_ignored
      start('PointMaze_UMaze-v3')
      listen('std_msgs/msg/Float64', 'reward')
      act([1.0])
      act([Float::NAN, 0.0])
      assert_empty @received['reward']
      act([0.0, 0.0])
      assert_equal 1, @received['reward'].size
    end

    def test_episodes
      start('PointMaze_UMaze-v3', auto_reset: false, max_episode_steps: 1)
      listen('std_msgs/msg/Bool', 'truncated')
      2.times { act([0.0, 0.0]) }
      assert_equal [true], @received['truncated']
      assert reset_by_service.success
      act([0.0, 0.0])
      assert_equal [true, true], @received['truncated']
    end

    def test_auto_reset
      start('PointMaze_UMaze-v3', max_episode_steps: 1)
      listen('std_msgs/msg/Bool', 'truncated')
      2.times { act([0.0, 0.0]) }
      assert_equal [true, true], @received['truncated']
    end

    def test_kitchen_goals_are_joined
      start('FrankaKitchen-v1')
      listen(ARRAY, 'desired_goal')
      act([0.0] * 9)
      assert_equal 17, @received['desired_goal'].last.size
    end

    def test_unknown_backend
      command = [Gem.ruby, "-I#{File.expand_path('../lib', __dir__)}", '-e', "require 'rbmujocogym_ai/ros2'"]
      output = IO.popen({ 'RBROS2_BACKEND' => 'other' }, command,
                        err: %i[child out], &:read)
      assert_includes output, 'RBROS2_BACKEND must be ros2 or emulator'
    end

    private

    def start(id, auto_reset: true, **options)
      @server = Gym::Ros2::EnvNode.new(Gym.make(id, **options), seed: 0, auto_reset: auto_reset)
      @executor.add_node(@server.node)
      @actions = @client.create_publisher(ARRAY, '/rbmujocogym/action', 10)
      @reset = @client.create_client('std_srvs/srv/Trigger', '/rbmujocogym/reset')
    end

    def listen(type, *topics)
      topics.each do |topic|
        @subscriptions << @client.create_subscription(type, "/rbmujocogym/#{topic}", 10) do |message|
          @received[topic] << (type == ARRAY ? message.data.to_a : message.data)
        end
      end
      spin
    end

    def act(values)
      @actions.publish(@actions.message_type.new(data: values))
      spin
    end

    def reset_by_service
      future = @reset.async_send_request(@reset.service_type::Request.new)
      @executor.spin_until_future_complete(future)
      future.get
    end

    # Kilka krótkich obrotów wystarcza także prawdziwemu ROS 2.
    def spin
      10.times do
        @executor.spin_some
        sleep 0.005
      end
    end
  end
end
