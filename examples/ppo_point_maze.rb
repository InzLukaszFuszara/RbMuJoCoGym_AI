# frozen_string_literal: true

# PPO dla kulki w otwartym labiryncie z nagrodą gęstą (RbTorchRL_AI).
# ruby -Ilib examples/ppo_point_maze.rb [liczba_kroków]
require 'rbmujocogym_ai/torchrl'

RL = RbTorchRLAI
FRAMES = Integer(ARGV.fetch(0, 80_000))
STEPS = 100
INPUTS = %i[observation desired_goal].freeze

RbTorchAI.manual_seed(0)
RbTorchAI.set_num_threads(1)

# Polityka liczy akcje dla wszystkich środowisk naraz.
make = lambda do |count, seed|
  envs = RL::Envs::SerialEnv.new(count) do |index|
    source = RbMuJoCoGymAI.make('PointMaze_OpenDense-v3', max_episode_steps: STEPS)
    RbMuJoCoGymAI::TorchRL.wrap(source, seed: seed + index)
  end
  RL::Envs::TransformedEnv.new(envs, RL::Envs::RewardSum.new)
end
env = make.call(20, 0)

mlp = lambda do |outputs|
  RL::Modules::MLP.new(in_features: 6, out_features: outputs, num_cells: [64, 64], activation: :tanh)
end
parameters = RL::Modules::TensorDictModule.new(
  RL::Modules::Sequential.new(mlp.call(4), RL::Modules::NormalParamExtractor.new),
  in_keys: INPUTS, out_keys: %i[loc scale]
)
actor = RL::Modules::ProbabilisticActor.new(parameters, in_keys: %i[loc scale], return_log_prob: true,
                                                        distribution_class: RL::Modules::Distributions::TanhNormal,
                                                        distribution_options: { low: -1.0, high: 1.0 })
critic = RL::Modules::ValueOperator.new(mlp.call(1), in_keys: INPUTS)
loss = RL::Objectives::ClipPPOLoss.new(actor, critic, normalize_advantage: true)
buffer = RL::Data::ReplayBuffer.new(storage: RL::Data::LazyTensorStorage.new(2000), batch_size: 250,
                                    sampler: RL::Data::SamplerWithoutReplacement.new)

# Średnia odległość od celu w ostatnim kroku epizodu.
final_distance = lambda do
  RbTorchAI::NoGradGuard.new do
    RL::Modules.with_exploration_type(:deterministic) do
      data = make.call(20, 1000).rollout(STEPS, policy: actor)
      distances = RbMuJoCoGymAI::Tensors.distance(data[:next, :achieved_goal], data[:next, :desired_goal])
      distances.select(1, -1).mean.item
    end
  end
end

before = final_distance.call
RL::Trainers::Trainer.new(
  collector: RL::Collectors::Collector.new(env, actor, frames_per_batch: 2000, total_frames: FRAMES),
  loss: loss, replay_buffer: buffer, optim_steps: 40, clear_buffer: true, clip_grad_norm: 0.5,
  optimizer: RbTorchAI::Optim::Adam.new(loss.parameters, lr: 1e-3),
  preprocess: RL::Objectives::GAE.new(gamma: 0.98, lmbda: 0.95, value_network: critic),
  logger: RL::Record::ConsoleLogger.new, log_interval: 5
).train

after = final_distance.call
puts format('Odległość od celu na końcu epizodu: %<before>.2f m przed uczeniem, %<after>.2f m po uczeniu',
            before: before, after: after)
abort 'Polityka nie nauczyła się zadania' if FRAMES >= 80_000 && after > 0.6 * before
