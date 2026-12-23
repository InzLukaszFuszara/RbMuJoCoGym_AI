# frozen_string_literal: true

require 'test_helper'

# Testy używają emulatora, chyba że RBROS2_BACKEND wskazuje ros2. Emulator wymaga Ruby 3.2, a gem rbros2 – 3.1.
if RUBY_VERSION >= '3.2' || ENV['RBROS2_BACKEND'] == 'ros2'
  ENV['RBROS2_BACKEND'] ||= 'emulator'
  require 'rbmujocogym_ai/ros2'

  # Raz na proces: ponowne RbROS2.init usuwa kontekst, z którego korzystają węzły jeszcze niezwolnione przez GC.
  # Dlatego węzeł w każdym teście ma nazwę testu, inaczej odpowiadałaby też usługa z poprzedniego.
  Minitest.after_run { RbROS2.shutdown if RbROS2.ok? }

  class Ros2Test < GymTest
    ARRAY = RbMuJoCoGymAI::Ros2::EnvNode::ARRAY
    NODE_OPTIONS = %i[auto_reset clock camera_every realtime node_options].freeze

    def setup
      RbROS2.init unless RbROS2.ok?
      @client = RbROS2::Node.new('client')
      @received = Hash.new { |hash, key| hash[key] = [] }
      @subscriptions = []
      @executor = RbROS2::Executors::SingleThreadedExecutor.new
      @executor.add_node(@client)
    end

    def teardown = @server&.env&.close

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

    def test_clock
      start('FetchReach-v4', clock: true, max_episode_steps: 2)
      @client.set_parameter(RbROS2::Parameter.new('use_sim_time', true))
      clocks = collect('rosgraph_msgs/msg/Clock', '/clock', &:clock)
      stamps = collect('sensor_msgs/msg/JointState', '/joint_states') { |message| message.header.stamp }
      3.times { act([0.0] * 4) }
      # Krok trwa 40 ms, a reset po drugim kroku nie cofa czasu.
      assert_equal([40, 80, 120], clocks.map { |time| nanoseconds(time) / 1_000_000 })
      assert_equal([40, 80, 80, 120], stamps.map { |time| nanoseconds(time) / 1_000_000 })
      assert_equal 120_000_000, @client.now.nanoseconds
    end

    def test_camera
      start('FetchReach-v4', camera_every: 2, render_mode: 'rgbd_tuple', width: 160, height: 120)
      images = collect('sensor_msgs/msg/Image', "/#{name}/camera/image_raw")
      depths = collect('sensor_msgs/msg/Image', "/#{name}/camera/depth/image_raw")
      infos = collect('sensor_msgs/msg/CameraInfo', "/#{name}/camera/camera_info")
      3.times { act([0.0] * 4) }
      assert_equal [1, 1, 1], [images, depths, infos].map(&:size)
      color = images.first
      assert_equal ['rgb8', 160, 120, 480, 160 * 120 * 3],
                   [color.encoding, color.width, color.height, color.step, color.data.size]
      assert_operator color.data.uniq.size, :>, 10
      assert_equal ['32FC1', 640, 'camera'], [depths.first.encoding, depths.first.step, depths.first.header.frame_id]
      assert_equal [80.0, 60.0], infos.first.k.to_a.values_at(2, 5)
      check_depth(depths.first, infos.first)
    rescue Gym::RenderingError => e
      skip e.message
    end

    def test_camera_needs_a_render_mode
      with_env('FetchReach-v4') do |env|
        assert_raises(ArgumentError) { Gym::Ros2::EnvNode.new(env, camera_every: 1) }
        assert_raises(ArgumentError) { Gym::Ros2::EnvNode.new(env, camera_every: 0) }
        assert_raises(ArgumentError) { Gym::Ros2::EnvNode.new(env, realtime: 0) }
      end
    end

    # Timer wykonuje kroki sam, a akcja działa do nadejścia następnej.
    def test_realtime
      start('PointMaze_UMaze-v3', realtime: 0.5, max_episode_steps: false)
      listen(ARRAY, 'observation')
      act([1.0, 0.0])
      act([1.0])
      from = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      count = @received['observation'].size
      spin_for(0.6)
      elapsed = Process.clock_gettime(Process::CLOCK_MONOTONIC) - from
      # Krok to 10 ms symulacji, więc przy połowie tempa 20 ms zegara. Timer nie nadrabia spóźnionych kroków.
      steps = @received['observation'].size - count
      assert_operator steps, :<=, (elapsed / 0.02) + 1
      assert_operator steps, :>=, 10
      assert_operator @received['observation'].last[2], :>, 0.1
    end

    # Timer korzysta z zegara węzła, więc może go napędzać /clock z innego programu.
    def test_realtime_follows_an_external_clock
      node_options = RbROS2::NodeOptions.new
      node_options.append_parameter_override('use_sim_time', true)
      start('PointMaze_UMaze-v3', realtime: 1.0, node_options: node_options, max_episode_steps: false)
      clock = @client.create_publisher('rosgraph_msgs/msg/Clock', '/clock', 10)
      set_clock(clock, 1_000_000_000)
      listen(ARRAY, 'observation')
      before = @received['observation'].size
      spin
      assert_equal before, @received['observation'].size
      5.times { |index| set_clock(clock, 1_000_000_000 + ((index + 1) * 10_000_000)) }
      assert_equal 5, @received['observation'].size - before
    end

    def test_unknown_backend
      command = [Gem.ruby, "-I#{File.expand_path('../lib', __dir__)}", '-e', "require 'rbmujocogym_ai/ros2'"]
      output = IO.popen({ 'RBROS2_BACKEND' => 'other' }, command,
                        err: %i[child out], &:read)
      assert_includes output, 'RBROS2_BACKEND must be ros2 or emulator'
    end

    private

    def start(id, **options)
      env = Gym.make(id, **options.except(*NODE_OPTIONS))
      @server = Gym::Ros2::EnvNode.new(env, name: name, seed: 0, **options.slice(*NODE_OPTIONS))
      @executor.add_node(@server.node)
      @actions = @client.create_publisher(ARRAY, "/#{name}/action", 10)
      @reset = @client.create_client('std_srvs/srv/Trigger', "/#{name}/reset")
    end

    def listen(type, *topics)
      topics.each do |topic|
        @subscriptions << @client.create_subscription(type, "/#{name}/#{topic}", 10) do |message|
          @received[topic] << (type == ARRAY ? message.data.to_a : message.data)
        end
      end
      spin
    end

    # Wiadomości z tematu w tablicy; blok może wybrać ich część.
    def collect(type, topic, &block)
      messages = []
      @subscriptions << @client.create_subscription(type, topic, 10) do |message|
        messages << (block ? block.call(message) : message)
      end
      spin
      messages
    end

    def nanoseconds(time) = (time.sec * 1_000_000_000) + time.nanosec

    def set_clock(publisher, time)
      seconds, rest = time.divmod(1_000_000_000)
      publisher.publish(publisher.message_type.new(clock: { sec: seconds, nanosec: rest }))
      spin
    end

    def spin_for(seconds)
      deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + seconds
      while Process.clock_gettime(Process::CLOCK_MONOTONIC) < deadline
        @executor.spin_some
        sleep 0.001
      end
    end

    # Głębia zgadza się z promieniami mj_ray puszczonymi przez piksele według macierzy k.
    def check_depth(message, info)
      values = message.data.pack('C*').unpack('e*')
      assert_equal 160 * 120, values.size
      right, up, forward = camera_axes
      errors = (0...160).step(8).to_a.product((0...120).step(8).to_a).filter_map do |x, y|
        across = (x + 0.5 - info.k[2]) / info.k[0]
        down = (y + 0.5 - info.k[5]) / info.k[4]
        ray = forward.zip(right, up).map { |ahead, side, top| ahead + (across * side) - (down * top) }
        length = ray_length(ray)
        (length - values[(y * 160) + x]).abs unless length.negative?
      end
      assert_operator errors.size, :>, 30
      # Na krawędziach przedmiotów promień może trafić w coś innego niż piksel.
      assert_operator errors.count { |error| error < 0.04 }, :>, 0.8 * errors.size
    end

    def camera_axes
      azimuth, elevation = Envs::FetchEnv::CAMERA.values_at(:azimuth, :elevation).map { |angle| angle * Math::PI / 180 }
      forward = [Math.cos(elevation) * Math.cos(azimuth), Math.cos(elevation) * Math.sin(azimuth), Math.sin(elevation)]
      right = [Math.sin(azimuth), -Math.cos(azimuth), 0.0]
      up = [-Math.sin(elevation) * Math.cos(azimuth), -Math.sin(elevation) * Math.sin(azimuth), Math.cos(elevation)]
      [right, up, forward]
    end

    def ray_length(ray)
      env = @server.env
      distance, target = Envs::FetchEnv::CAMERA.values_at(:distance, :lookat)
      position = target.zip(camera_axes.last).map { |value, ahead| value - (distance * ahead) }
      MuJoCo.mj_ray(env.model, env.data, position, ray, nil, true, -1, nil, nil)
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
