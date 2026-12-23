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
    # Usługa ~/reset (std_srvs/srv/Trigger) zaczyna nowy epizod.
    #
    #   RbROS2.init
    #   node = RbMuJoCoGymAI::Ros2::EnvNode.new(RbMuJoCoGymAI.make('FetchReach-v4'))
    #   RbROS2.spin(node.node)
    class EnvNode
      ARRAY = 'std_msgs/msg/Float64MultiArray'
      SCALARS = { reward: 'std_msgs/msg/Float64', terminated: 'std_msgs/msg/Bool', truncated: 'std_msgs/msg/Bool',
                  success: 'std_msgs/msg/Bool' }.freeze
      JOINT_STATE = 'sensor_msgs/msg/JointState'
      SINGLE_JOINTS = [MuJoCo::MJJNT_HINGE, MuJoCo::MJJNT_SLIDE].freeze

      # Węzeł RbROS2::Node do przekazania executorowi oraz środowisko.
      attr_reader :node, :env

      # auto_reset: nowy epizod zaczyna się sam po zakończeniu poprzedniego.
      def initialize(env, name: 'rbmujocogym', namespace: '', seed: nil, auto_reset: true)
        @env = env
        @auto_reset = auto_reset
        @node = ::RbROS2::Node.new(name, namespace)
        @joints = joints
        create_publishers
        @subscription = node.create_subscription(ARRAY, '~/action', 10) { |message| step(message.data.to_a) }
        @service = node.create_service('std_srvs/srv/Trigger', '~/reset') do |_request, response|
          answer_reset(response)
        end
        reset(seed: seed)
      end

      # Zaczyna epizod i publikuje pierwszą obserwację.
      def reset(seed: nil)
        observation, = env.reset(seed: seed)
        @finished = false
        publish_state(observation)
      end

      # Wykonuje krok i publikuje wynik. Błędna akcja trafia do dziennika i nie zatrzymuje węzła.
      def step(action)
        return node.logger.error('The episode is over, call ~/reset') if @finished
        return node.logger.error("Rejected action: #{action.inspect}") unless valid?(action)

        observation, reward, terminated, truncated, info = env.step(action)
        success = info[:is_success] || info[:success] || false
        { reward: reward, terminated: terminated, truncated: truncated, success: success }
          .each { |topic, value| publish(topic, data: value) }
        publish_state(observation)
        @finished = terminated || truncated
        reset if @finished && @auto_reset
      end

      private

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
        publish(:joint_states, header: { stamp: node.now.to_msg }, name: @joints.map(&:first),
                               position: @joints.map { |_, qpos, _| simulation.qpos[qpos] },
                               velocity: @joints.map { |_, _, qvel| simulation.qvel[qvel] })
      end
    end
  end
end
