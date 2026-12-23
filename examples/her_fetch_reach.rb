# frozen_string_literal: true

# SAC z Hindsight Experience Replay dla FetchReach-v4 z nagrodą rzadką (RbTorchRL_AI).
# ruby -Ilib examples/her_fetch_reach.rb [liczba_epizodów]
require 'rbmujocogym_ai/torchrl'

RL = RbTorchRLAI
EPISODES = Integer(ARGV.fetch(0, 50))
WARMUP = 10
STEPS = 50
TRIALS = 10
INPUTS = %i[observation desired_goal].freeze

RbTorchAI.manual_seed(0)
# Małe sieci liczą się szybciej w jednym wątku.
RbTorchAI.set_num_threads(1)

source = RbMuJoCoGymAI.make('FetchReach-v4')
env = RbMuJoCoGymAI::TorchRL.wrap(source, seed: 0)
hindsight = RbMuJoCoGymAI::TorchRL::Hindsight.new(source, goals_per_step: 4, seed: 0)

# Sieć z wejściem przesuniętym i przeskalowanym. Położenia ramienia różnią się o centymetry, więc bez tego
# sieć prawie nie widzi różnic między stanami.
class ScaledMLP < RbTorchAI::Nn::Module
  extend RL::Modules::Rebuildable

  def initialize(mean, deviation, extra, outputs)
    super('ScaledMLP')
    @mean = mean
    @deviation = deviation
    @network = register_module('network', RL::Modules::MLP.new(in_features: mean.numel + extra, out_features: outputs,
                                                               num_cells: [128, 128], activation: :relu))
  end

  def forward(observation, goal, *rest)
    state = (RbTorchAI.cat([observation, goal], -1) - @mean) / @deviation
    @network.forward(RbTorchAI.cat([state, *rest], -1))
  end
end

# Losowe epizody dają skalę wejść i pierwsze dane do uczenia.
warmup = Array.new(WARMUP) { env.rollout(STEPS) }
states = RbTorchAI.cat(warmup.map { |episode| RbTorchAI.cat([episode[:observation], episode[:desired_goal]], -1) }, 0)
mean = states.mean([0])
deviation = (states - mean).square.mean([0]).sqrt.clamp_min(1e-2)

parameters = RL::Modules::TensorDictModule.new(
  RL::Modules::Sequential.new(ScaledMLP.new(mean, deviation, 0, 8), RL::Modules::NormalParamExtractor.new),
  in_keys: INPUTS, out_keys: %i[loc scale]
)
actor = RL::Modules::ProbabilisticActor.new(parameters, in_keys: %i[loc scale],
                                                        distribution_class: RL::Modules::Distributions::TanhNormal,
                                                        distribution_options: { low: -1.0, high: 1.0 })
qvalue = RL::Modules::ValueOperator.new(ScaledMLP.new(mean, deviation, 4, 1), in_keys: [*INPUTS, :action])
loss = RL::Objectives::SACLoss.new(actor, qvalue, action_spec: env.action_spec, alpha_init: 0.1)
loss.make_value_estimator(:td0, gamma: 0.95)
optimizer = RbTorchAI::Optim::Adam.new(loss.parameters, lr: 1e-3)
target = RL::Objectives::SoftUpdate.new(loss, tau: 0.02)
buffer = RL::Data::ReplayBuffer.new(storage: RL::Data::LazyTensorStorage.new((WARMUP + EPISODES) * STEPS * 5),
                                    batch_size: 256)

success = lambda do |episode|
  source.success?(episode[:next, :achieved_goal], episode[:next, :desired_goal])[-1].item
end
evaluate = lambda do
  RbTorchAI::NoGradGuard.new do
    RL::Modules.with_exploration_type(:deterministic) do
      Array.new(TRIALS) { success.call(env.rollout(STEPS, policy: actor)) }.count(true) / TRIALS.to_f
    end
  end
end

puts format('Przed uczeniem: %.0f%% osiągniętych celów', 100 * evaluate.call)
warmup.each { |episode| buffer.extend(hindsight.call(episode)) }
1.upto(EPISODES) do |number|
  episode = RbTorchAI::NoGradGuard.new { env.rollout(STEPS, policy: actor) }
  buffer.extend(hindsight.call(episode.exclude(:loc, :scale)))
  40.times do
    losses = loss.call(buffer.sample)
    optimizer.zero_grad
    loss.total(losses).backward
    optimizer.step
    target.step
  end
  puts format('Epizod %<number>d: %<rate>.0f%%', number: number, rate: 100 * evaluate.call) if (number % 10).zero?
end

rate = evaluate.call
puts format('Po uczeniu: %.0f%% osiągniętych celów', 100 * rate)
env.close
abort 'Polityka nie nauczyła się zadania' if EPISODES >= 50 && rate < 0.8
