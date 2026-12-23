# frozen_string_literal: true

# Symulacja w czasie rzeczywistym jako węzeł ROS 2: publikuje /clock i obraz z kamery, a drugi węzeł steruje chwytakiem
# na zegarze symulacji. RBROS2_BACKEND=emulator ruby -Ilib examples/ros2_realtime_camera.rb [sekundy] [katalog]
#
# Co sekundę symulacji obraz odebrany z tematu trafia do pliku PNG w katalogu.
require 'fileutils'
require 'rbmujocogym_ai/ros2'

SECONDS = Integer(ARGV.fetch(0, 5))
DIRECTORY = ARGV.fetch(1, 'tmp/ros2_camera')
ARRAY = RbMuJoCoGymAI::Ros2::EnvNode::ARRAY
GAIN = 5.0
FileUtils.mkdir_p(DIRECTORY)

RbROS2.init
# Regulator korzysta z czasu symulacji, a nie z zegara komputera.
options = RbROS2::NodeOptions.new
options.append_parameter_override('use_sim_time', true)
client = RbROS2::Node.new('controller', options: options)
actions = client.create_publisher(ARRAY, '/rbmujocogym/action', 10)

goal = position = nil
distances = []
saved = []
subscriptions = [
  client.create_subscription(ARRAY, '/rbmujocogym/desired_goal', 10) { |message| goal = message.data.to_a },
  client.create_subscription(ARRAY, '/rbmujocogym/achieved_goal', 10) { |message| position = message.data.to_a },
  client.create_subscription('std_msgs/msg/Bool', '/rbmujocogym/truncated', 10) do |message|
    distances << Math.sqrt(goal.zip(position).sum { |target, current| (target - current)**2 }) if message.data
  end
]
subscriptions << client.create_subscription('sensor_msgs/msg/Image', '/rbmujocogym/camera/image_raw', 10) do |message|
  stamp = message.header.stamp
  next unless stamp.nanosec.zero?

  image = RbTorchAI.from_bytes(message.data.pack('C*'), [message.height, message.width, 3], :uint8)
  RbMuJoCoGymAI::Rendering.save_png(image, File.join(DIRECTORY, "#{stamp.sec}s.png"))
  # Nowy epizod zaczyna się w chwili końca poprzedniego, więc jego pierwszy obraz ma ten sam czas.
  saved |= [stamp.sec]
end
env = RbMuJoCoGymAI.make('FetchReach-v4', max_episode_steps: 50, render_mode: 'rgb_array', width: 320, height: 240)
# Krok trwa 40 ms, więc co piąty daje 5 obrazów na sekundę.
server = RbMuJoCoGymAI::Ros2::EnvNode.new(env, seed: 0, clock: true, camera_every: 5, realtime: 1.0)

# Regulator proporcjonalny działa 20 razy na sekundę symulacji.
timer = client.create_timer(RbROS2::Duration.from_seconds(0.05)) do
  next unless goal && position

  offset = goal.zip(position).map { |target, current| (GAIN * (target - current)).clamp(-1.0, 1.0) }
  actions.publish(actions.message_type.new(data: [*offset, 0.0]))
end

executor = RbROS2::Executors::SingleThreadedExecutor.new
[server.node, client].each { |node| executor.add_node(node) }
start = Process.clock_gettime(Process::CLOCK_MONOTONIC)
limit = start + (10 * SECONDS) + 60
executor.spin_once(RbROS2::Duration.from_seconds(0.1)) while saved.max.to_i < SECONDS &&
                                                             Process.clock_gettime(Process::CLOCK_MONOTONIC) < limit
elapsed = Process.clock_gettime(Process::CLOCK_MONOTONIC) - start
puts format('%<simulated>d s symulacji zajęło %<elapsed>.1f s, obrazy: %<images>s',
            simulated: saved.max.to_i, elapsed: elapsed, images: saved.map { |second| "#{second}s.png" }.join(', '))
puts "Odległość od celu na końcu epizodów: #{distances.map { |distance| "#{(100 * distance).round(1)} cm" }.join(', ')}"
timer.cancel
server.env.close
RbROS2.shutdown
abort 'Zegar symulacji nie doszedł do końca' if saved.max.to_i < SECONDS
