# frozen_string_literal: true

# MAPPO: dwaj agenci sterują tylną i przednią nogą geparda, który ma biec w prawo (RbTorchRL_AI).
# ruby -Ilib examples/mappo_half_cheetah.rb [liczba_kroków]
require 'rbmujocogym_ai/torchrl'

RL = RbTorchRLAI
FRAMES = Integer(ARGV.fetch(0, 120_000))
ENVS = 10
STEPS = 200
PER_BATCH = ENVS * STEPS

RbTorchAI.manual_seed(0)
RbTorchAI.set_num_threads(1)

make = lambda do |seed|
  RL::Envs::SerialEnv.new(ENVS) do |index|
    source = RbMuJoCoGymAI.make_multi_agent('HalfCheetah', '2x3', max_episode_steps: STEPS)
    RbMuJoCoGymAI::TorchRL.wrap_multi_agent(source, seed: seed + index)
  end
end
env = make.call(0)
agents, inputs = env.observation_spec[:agents, :observation].shape.last(2)
actions = env.action_spec[:agents, :action].shape.last

# Każdy agent ma własne wagi, bo nogi są różne. Krytyk w czasie uczenia widzi obserwacje obu agentów.
network = lambda do |outputs, centralized|
  RL::Modules::MultiAgentMLP.new(in_features: inputs, out_features: outputs, n_agents: agents, num_cells: [64, 64],
                                 activation: :tanh, centralized: centralized, share_params: false)
end
parameters = RL::Modules::TensorDictModule.new(
  RL::Modules::Sequential.new(network.call(2 * actions, false), RL::Modules::NormalParamExtractor.new),
  in_keys: [%i[agents observation]], out_keys: [%i[agents loc], %i[agents scale]]
)
actor = RL::Modules::ProbabilisticActor.new(parameters, in_keys: [%i[agents loc], %i[agents scale]],
                                                        out_key: %i[agents action], return_log_prob: true,
                                                        distribution_class: RL::Modules::Distributions::TanhNormal,
                                                        distribution_options: { low: -1.0, high: 1.0 })
critic = RL::Modules::TensorDictModule.new(network.call(1, true), in_keys: [%i[agents observation]],
                                                                  out_keys: [%i[agents state_value]])
loss = RL::Objectives::MAPPOLoss.new(actor, critic, value_norm: RL::Modules::PopArtValueNorm.new(beta: 0.99),
                                                    entropy_coeff: 0.0)
loss.make_value_estimator(gamma: 0.95, lmbda: 0.95)
buffer = RL::Data::ReplayBuffer.new(storage: RL::Data::LazyTensorStorage.new(PER_BATCH), batch_size: 250,
                                    sampler: RL::Data::SamplerWithoutReplacement.new)

# Średnia suma nagród w epizodzie, czyli głównie przebyta droga podzielona przez czas kroku.
evaluate = lambda do
  RbTorchAI::NoGradGuard.new do
    RL::Modules.with_exploration_type(:deterministic) do
      make.call(1000).rollout(STEPS, policy: actor).get(%i[next reward]).sum([1]).mean.item
    end
  end
end

before = evaluate.call
RL::Trainers::Trainer.new(
  collector: RL::Collectors::Collector.new(env, actor, frames_per_batch: PER_BATCH, total_frames: FRAMES),
  loss: loss, replay_buffer: buffer, optim_steps: 60, clear_buffer: true, clip_grad_norm: 0.5,
  optimizer: RbTorchAI::Optim::Adam.new(loss.parameters, lr: 1e-3), preprocess: loss.value_estimator,
  logger: RL::Record::ConsoleLogger.new, log_interval: 5
).train
after = evaluate.call

puts format('Suma nagród w epizodzie: %<before>.0f przed uczeniem, %<after>.0f po uczeniu',
            before: before, after: after)
abort 'Agenci nie nauczyli się biegać' if FRAMES >= 120_000 && after < before + 50
