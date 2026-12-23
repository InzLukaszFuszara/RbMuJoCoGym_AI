# frozen_string_literal: true

# Środowisko jako węzeł ROS 2 i drugi węzeł, który steruje nim przez tematy.
# RBROS2_BACKEND=emulator ruby -Ilib examples/ros2_env_node.rb [liczba_kroków]
require 'rbmujocogym_ai/ros2'

STEPS = Integer(ARGV.fetch(0, 50))
ARRAY = RbMuJoCoGymAI::Ros2::EnvNode::ARRAY
GAIN = 10.0

RbROS2.init
server = RbMuJoCoGymAI::Ros2::EnvNode.new(RbMuJoCoGymAI.make('FetchReach-v4', max_episode_steps: false), seed: 0)
client = RbROS2::Node.new('controller')
actions = client.create_publisher(ARRAY, '/rbmujocogym/action', 10)

goal = position = nil
connected = started = false
steps = 0
subscriptions = [
  client.create_subscription(ARRAY, '/rbmujocogym/desired_goal', 10) { |message| goal = message.data.to_a },
  client.create_subscription(ARRAY, '/rbmujocogym/achieved_goal', 10) { |message| position = message.data.to_a }
]
# Regulator proporcjonalny: przesuwa chwytak w stronę celu po każdej obserwacji.
subscriptions << client.create_subscription(ARRAY, '/rbmujocogym/observation', 10) do
  connected = true
  next unless started

  steps += 1
  offset = goal.zip(position).map { |target, current| (GAIN * (target - current)).clamp(-1.0, 1.0) }
  actions.publish(actions.message_type.new(data: [*offset, 0.0])) if steps <= STEPS
end

executor = RbROS2::Executors::SingleThreadedExecutor.new
[server.node, client].each { |node| executor.add_node(node) }
deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + 60
# W ROS 2 tematy łączą się w tle, a wcześniejsze wiadomości przepadają. Regulator rusza, gdy dotarły już wszystkie trzy.
until goal && position && connected
  abort 'Brak wiadomości ze środowiska' if Process.clock_gettime(Process::CLOCK_MONOTONIC) > deadline
  server.reset
  5.times do
    sleep 0.02
    executor.spin_some
  end
end
started = true
server.reset
executor.spin_some while steps <= STEPS && Process.clock_gettime(Process::CLOCK_MONOTONIC) < deadline

distance = Math.sqrt(goal.zip(position).sum { |target, current| (target - current)**2 })
puts format('Po %<steps>d krokach chwytak jest %<distance>.1f cm od celu', steps: steps - 1, distance: 100 * distance)
server.env.close
RbROS2.shutdown
abort 'Chwytak nie dotarł do celu' if STEPS >= 50 && distance > 0.05
