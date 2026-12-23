# frozen_string_literal: true

# Uczenie z obrazu dla FetchReach-v4 (RbTorchRL_AI). Nauczyciel zna położenie celu, a uczeń widzi tylko
# kolory i głębię z kamery oraz położenie chwytaka. Naśladuje nauczyciela także w stanach, do których sam trafił
# (DAgger).
# ruby -Ilib examples/bc_from_pixels.rb [liczba_rund]
require 'rbmujocogym_ai/torchrl'

RL = RbTorchRLAI
ROUNDS = Integer(ARGV.fetch(0, 3))
EPISODES = 80
STEPS = 5
UPDATES = 200
TRIALS = 20
SIZE = 64

RbTorchAI.manual_seed(0)
RbTorchAI.set_num_threads(2)

source = RbMuJoCoGymAI.make('FetchReach-v4', render_mode: 'rgbd_tuple', width: SIZE, height: SIZE,
                                             default_camera_config: { distance: 0.8, elevation: -35.0 })
env = RbMuJoCoGymAI::TorchRL.wrap(source, seed: 0, from_pixels: true)

# Każda mapa cech sieci splotowej wskazuje jeden punkt obrazu. Akcja zależy od położenia i głębi tych punktów
# oraz od położenia chwytaka. Celu sieć nie dostaje.
class PixelPolicy < RbTorchAI::Nn::Module
  extend RL::Modules::Rebuildable

  GRIP = [1.34, 0.75, 0.53].freeze
  POINTS = 16
  # Bok mapy cech.
  SIDE = SIZE / 2

  def initialize
    super('PixelPolicy')
    @grip = RbTorchAI.tensor(GRIP)
    # Głębia w tej scenie mieści się w wąskim zakresie, więc jest rozciągana do zakresu kolorów.
    @offset = RbTorchAI.tensor([0.5, 0.5, 0.5, 0.96]).reshape([4, 1, 1])
    @scale = RbTorchAI.tensor([2.0, 2.0, 2.0, 50.0]).reshape([4, 1, 1])
    line = RbTorchAI.tensor(Array.new(SIDE) { |index| (2.0 * index / (SIDE - 1)) - 1.0 })
    @columns = line.repeat([SIDE])
    @rows = line.reshape([-1, 1]).expand([SIDE, SIDE]).reshape([-1])
    @maps = register_module('maps', RL::Modules::ConvNet.new(in_channels: 4, num_cells: [16, POINTS],
                                                             kernel_sizes: [5, 3], strides: [2, 1], paddings: [2, 1],
                                                             activation: :relu))
    @action = register_module('action', RL::Modules::MLP.new(in_features: (3 * POINTS) + 3, out_features: 4,
                                                             num_cells: [128, 128], activation: :relu))
  end

  def forward(pixels, observation)
    images = (pixels - @offset) * @scale
    batch = images.sizes[0...-3]
    weights = @maps.forward(images).reshape([*batch, POINTS, SIDE * SIDE]).softmax(-1)
    depth = images.select(-3, 3).reshape([*batch, SIDE, 2, SIDE, 2]).mean([-3, -1]).reshape([*batch, 1, SIDE * SIDE])
    points = [@columns, @rows, depth].map { |values| (weights * values).sum([-1]) }
    grip = (observation.narrow(-1, 0, 3) - @grip) * 10.0
    @action.forward(RbTorchAI.cat([*points, grip], -1)).tanh
  end
end

# Nauczyciel przesuwa chwytak prosto do celu.
def teacher(data)
  offset = (data[:desired_goal] - data[:achieved_goal]) * 10.0
  RbTorchAI.cat([offset, RbTorchAI.zeros_like(offset.narrow(-1, 0, 1))], -1).clamp(-0.95, 0.95)
end

student = RL::Modules::TensorDictModule.new(PixelPolicy.new, in_keys: %i[pixels observation], out_keys: [:action])
explorer = ->(data) { data.set(:action, env.action_spec.rand) }
optimizer = RbTorchAI::Optim::Adam.new(student.parameters, lr: 3e-3)
buffer = RL::Data::ReplayBuffer.new(storage: RL::Data::LazyTensorStorage.new(ROUNDS * EPISODES * STEPS), batch_size: 64)

evaluate = lambda do
  RbTorchAI::NoGradGuard.new do
    reached = Array.new(TRIALS) do
      episode = env.rollout(12, policy: student)
      source.success?(episode[:next, :achieved_goal], episode[:next, :desired_goal])[-1].item
    end
    reached.count(true) / TRIALS.to_f
  end
end

puts format('Przed uczeniem: %.0f%% osiągniętych celów', 100 * evaluate.call)
1.upto(ROUNDS) do |round|
  RbTorchAI::NoGradGuard.new do
    EPISODES.times do
      episode = env.rollout(STEPS, policy: round == 1 ? explorer : student)
      episode.set(:action, teacher(episode))
      buffer.extend(episode.select(:pixels, :observation, :action))
    end
  end
  error = nil
  UPDATES.times do |update|
    # Ruby nie widzi rozmiaru tensorów, więc trzeba mu przypomnieć o zwolnieniu pamięci.
    GC.start if (update % 20).zero?
    batch = buffer.sample
    expected = batch[:action]
    error = (student.call(batch)[:action] - expected).square.mean
    optimizer.zero_grad
    error.backward
    optimizer.step
  end
  puts format('Runda %<round>d: błąd naśladowania %<error>.4f', round: round, error: error.item)
end

rate = evaluate.call
puts format('Po uczeniu: %.0f%% osiągniętych celów na podstawie obrazu', 100 * rate)
env.close
abort 'Uczeń nie nauczył się zadania' if ROUNDS >= 3 && rate < 0.8
