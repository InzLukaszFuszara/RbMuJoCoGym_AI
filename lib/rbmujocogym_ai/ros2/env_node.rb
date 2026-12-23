# frozen_string_literal: true

module RbMuJoCoGymAI
  module Ros2
    # Węzeł ROS 2, który udostępnia środowisko innym programom.
    #
    # Każda wiadomość w temacie ~/action (std_msgs/msg/Float64MultiArray) wykonuje jeden krok. Węzeł publikuje potem:
    # * joint_states (sensor_msgs/msg/JointState) – stawy o jednym stopniu swobody,
    # * ~/reward (std_msgs/msg/Float64), ~/terminated, ~/truncated i ~/success (std_msgs/msg/Bool),
    # * ~/achieved_goal i ~/desired_goal (std_msgs/msg/Float64MultiArray) – tylko w środowiskach z celem,
    # * ~/observation (std_msgs/msg/Float64MultiArray) – zawsze na końcu, więc oznacza komplet danych kroku.
    #
    # Usługa ~/reset (std_srvs/srv/Trigger) zaczyna nowy epizod. Opcje dodają czas symulacji w /clock (SimClock),
    # obraz (Camera) i kroki w czasie rzeczywistym.
    #
    #   RbROS2.init
    #   node = RbMuJoCoGymAI::Ros2::EnvNode.new(RbMuJoCoGymAI.make('FetchReach-v4'))
    #   RbROS2.spin(node.node)
    class EnvNode
      # Typ wiadomości z akcją i obserwacjami.
      ARRAY = 'std_msgs/msg/Float64MultiArray'
      SCALARS = { reward: 'std_msgs/msg/Float64', terminated: 'std_msgs/msg/Bool', truncated: 'std_msgs/msg/Bool',
                  success: 'std_msgs/msg/Bool' }.freeze
      JOINT_STATE = 'sensor_msgs/msg/JointState'
      SINGLE_JOINTS = [MuJoCo::MJJNT_HINGE, MuJoCo::MJJNT_SLIDE].freeze
      private_constant :SCALARS, :JOINT_STATE, :SINGLE_JOINTS

      # Węzeł RbROS2::Node do przekazania executorowi oraz środowisko.
      attr_reader :node, :env

      # auto_reset: nowy epizod zaczyna się sam po zakończeniu poprzedniego.
      # clock: publikuje czas symulacji w /clock i używa go w nagłówkach wiadomości.
      # camera_every: co ile kroków publikować obraz; nil wyłącza obraz. Wymaga render_mode w make.
      # realtime: tempo symulacji względem zegara, np. 1.0 albo 0.5. Kroki wykonuje wtedy timer, a ~/action tylko
      # zmienia akcję, która działa do nadejścia następnej. Po reset jest zerowa. Bez tej opcji krok wykonuje
      # każda wiadomość.
      # node_options: RbROS2::NodeOptions, np. z parametrem use_sim_time, żeby timer słuchał /clock z innego programu.
      def initialize(env, name: 'rbmujocogym', namespace: '', seed: nil, auto_reset: true, clock: false,
                     camera_every: nil, realtime: nil, node_options: nil)
        check_options(camera_every, realtime)
        @env = env
        @auto_reset = auto_reset
        @node = ::RbROS2::Node.new(name, namespace, options: node_options)
        @joints = joints
        @clock = SimClock.new(node, step: env.dt) if clock
        @camera = Camera.new(node, env) if camera_every
        @camera_every = camera_every
        create_publishers
        create_inputs(realtime)
        reset(seed: seed)
      end

      # Zaczyna epizod i publikuje pierwszą obserwację.
      def reset(seed: nil)
        observation, = env.reset(seed: seed)
        @finished = false
        @steps = 0
        @action = [0.0] * env.action_space.low.size
        publish_state(observation)
      end

      # Wykonuje krok i publikuje wynik. Błędna akcja trafia do dziennika i nie zatrzymuje węzła.
      def step(action)
        return node.logger.error('The episode is over, call ~/reset') if @finished
        return node.logger.error("Rejected action: #{action.inspect}") unless valid?(action)

        observation, reward, terminated, truncated, info = env.step(action)
        @steps += 1
        @clock&.advance
        success = info[:is_success] || info[:success] || false
        { reward: reward, terminated: terminated, truncated: truncated, success: success }
          .each { |topic, value| publish(topic, data: value) }
        publish_state(observation)
        @finished = terminated || truncated
        reset if @finished && @auto_reset
      end

      private

      def check_options(camera_every, realtime)
        unless camera_every.nil? || (camera_every.is_a?(Integer) && camera_every.positive?)
          raise ArgumentError, "camera_every must be a positive integer, got #{camera_every.inspect}"
        end
        return if realtime.nil? || (realtime.is_a?(Numeric) && realtime.positive?)

        raise ArgumentError, "realtime must be a positive number, got #{realtime.inspect}"
      end

      def create_inputs(realtime)
        receive = realtime ? method(:hold) : method(:step)
        @subscription = node.create_subscription(ARRAY, '~/action', 10) { |message| receive.call(message.data.to_a) }
        @service = node.create_service('std_srvs/srv/Trigger', '~/reset') do |_request, response|
          answer_reset(response)
        end
        @timer = create_timer(::RbROS2::Duration.from_seconds(env.dt / realtime)) if realtime
      end

      # Timer działa na zegarze węzła. Gdy węzeł sam publikuje /clock, zegar czekałby na własne kroki, dlatego tempo
      # wyznacza wtedy zegar systemowy.
      def create_timer(period)
        tick = -> { step(@action) unless @finished }
        @clock ? node.create_wall_timer(period, &tick) : node.create_timer(period, &tick)
      end

      def hold(action)
        return node.logger.error("Rejected action: #{action.inspect}") unless valid?(action)

        @action = action
      end

      def stamp = @clock ? @clock.stamp : node.now.to_msg

      def valid?(action) = action.size == env.action_space.low.size && action.all?(&:finite?)

      def answer_reset(response)
        reset
        response.success = true
      end

      def goals? = env.observation_space.is_a?(Spaces::Dict)

      def create_publishers
        arrays = goals? ? %i[observation achieved_goal desired_goal] : %i[observation]
        @publishers = arrays.to_h { |topic| [topic, ARRAY] }.merge(SCALARS).to_h do |topic, type|
          [topic, node.create_publisher(type, "~/#{topic}", 10)]
        end
        @publishers[:joint_states] = node.create_publisher(JOINT_STATE, 'joint_states', 10)
      end

      def publish(topic, **fields)
        publisher = @publishers.fetch(topic)
        publisher.publish(publisher.message_type.new(**fields))
      end

      def publish_state(observation)
        publish_joints
        @camera.publish(stamp) if @camera && (@steps % @camera_every).zero?
        observation = { observation: observation } unless goals?
        observation.sort_by { |key, _| key == :observation ? 1 : 0 }.each do |key, value|
          publish(key, data: numbers(value))
        end
      end

      # Cele kuchni to Hash; wartości zadań są wtedy połączone w kolejności zadań.
      def numbers(value) = value.is_a?(Hash) ? value.values.flat_map { |item| numbers(item) } : Tensors.floats(value)

      def joints
        model = env.simulation.model
        env.simulation.names(:joint).filter_map do |name|
          index = env.simulation.id(:joint, name)
          [name, model.jnt_qposadr[index], model.jnt_dofadr[index]] if SINGLE_JOINTS.include?(model.jnt_type[index])
        end
      end

      def publish_joints
        simulation = env.simulation
        publish(:joint_states, header: { stamp: stamp }, name: @joints.map(&:first),
                               position: @joints.map { |_, qpos, _| simulation.qpos[qpos] },
                               velocity: @joints.map { |_, _, qvel| simulation.qvel[qvel] })
      end
    end
  end
end
