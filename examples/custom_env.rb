# frozen_string_literal: true

# Własne środowisko z samouczka (TUTORIAL.md): wózek na szynie dojeżdża do celu i się zatrzymuje. Uczy go PPO.
# ruby -Ilib examples/custom_env.rb [liczba_kroków]
require 'rbmujocogym_ai/torchrl'

RL = RbTorchRLAI
FRAMES = Integer(ARGV.fetch(0, 40_000))
STEPS = 100

# Wózek na szynie z napędem i celem na szynie.
class CartEnv < RbMuJoCoGymAI::Envs::MujocoEnv
  MODEL = <<~XML
    <mujoco model="cart">
      <option timestep="0.01"/>
      <worldbody>
        <light pos="0 0 3"/>
        <geom name="rail" type="capsule" fromto="-1.2 0 0 1.2 0 0" size="0.02" contype="0" conaffinity="0"/>
        <body name="cart">
          <joint name="slide" type="slide" axis="1 0 0" range="-1 1" limited="true" damping="0.5"/>
          <geom name="box" type="box" size="0.1 0.06 0.05" mass="1" rgba="0.2 0.4 0.8 1"/>
        </body>
        <site name="target" pos="0 0 0.15" size="0.04" rgba="1 0 0 1"/>
      </worldbody>
      <actuator>
        <motor name="motor" joint="slide" gear="5" ctrlrange="-1 1" ctrllimited="true"/>
      </actuator>
    </mujoco>
  XML

  def initialize(control_cost: 0.01)
    @control_cost = control_cost
    @target = 0.0
    super(MODEL, frame_skip: 4, observation_size: 3)
  end

  # Krok bez obserwacji: [nagroda, terminated, truncated, info].
  def advance(action)
    force = action_values(action).first.clamp(-1.0, 1.0)
    simulate([force])
    distance = (simulation.qpos[0] - @target).abs
    [-distance - (@control_cost * force * force), false, false, { distance: distance }]
  end

  def observation_values = [simulation.qpos[0], simulation.qvel[0], @target]

  private

  def reset_model
    @target = np_random.uniform(-0.8, 0.8)
    model.site_pos.row(simulation.id(:site, 'target')).replace([@target, 0.0, 0.15])
    set_state([np_random.uniform(-0.8, 0.8)], [0.0])
  end
end

RbMuJoCoGymAI.register('Cart-v0', CartEnv, max_episode_steps: STEPS)
RbTorchAI.manual_seed(0)
RbTorchAI.set_num_threads(1)

checked = RbMuJoCoGymAI.make('Cart-v0')
RbMuJoCoGymAI.check_env(checked)
checked.close

make = lambda do |seed|
  source = RbMuJoCoGymAI.make_vec('Cart-v0', 20, autoreset: :disabled)
  RL::Envs::TransformedEnv.new(RbMuJoCoGymAI::TorchRL.wrap_vector(source, seed: seed), RL::Envs::RewardSum.new)
end

mlp = lambda do |outputs|
  RL::Modules::MLP.new(in_features: 3, out_features: outputs, num_cells: [32, 32], activation: :tanh)
end
parameters = RL::Modules::TensorDictModule.new(
  RL::Modules::Sequential.new(mlp.call(2), RL::Modules::NormalParamExtractor.new),
  in_keys: [:observation], out_keys: %i[loc scale]
)
actor = RL::Modules::ProbabilisticActor.new(parameters, in_keys: %i[loc scale], return_log_prob: true,
                                                        distribution_class: RL::Modules::Distributions::TanhNormal,
                                                        distribution_options: { low: -1.0, high: 1.0 })
critic = RL::Modules::ValueOperator.new(mlp.call(1), in_keys: [:observation])
loss = RL::Objectives::ClipPPOLoss.new(actor, critic, normalize_advantage: true)

# Średnia odległość od celu w ostatnim kroku epizodu.
final_distance = lambda do
  RbTorchAI::NoGradGuard.new do
    RL::Modules.with_exploration_type(:deterministic) do
      last = make.call(1000).rollout(STEPS, policy: actor)[:next, :observation].select(1, -1)
      (last.select(1, 0) - last.select(1, 2)).abs.mean.item
    end
  end
end

before = final_distance.call
RL::Trainers::Trainer.new(
  collector: RL::Collectors::Collector.new(make.call(0), actor, frames_per_batch: 2000, total_frames: FRAMES),
  loss: loss, optim_steps: 40, clear_buffer: true, clip_grad_norm: 0.5,
  replay_buffer: RL::Data::ReplayBuffer.new(storage: RL::Data::LazyTensorStorage.new(2000), batch_size: 250,
                                            sampler: RL::Data::SamplerWithoutReplacement.new),
  optimizer: RbTorchAI::Optim::Adam.new(loss.parameters, lr: 1e-3),
  preprocess: RL::Objectives::GAE.new(gamma: 0.98, lmbda: 0.95, value_network: critic),
  logger: RL::Record::ConsoleLogger.new, log_interval: 5
).train

after = final_distance.call
puts format('Odległość od celu na końcu epizodu: %<before>.2f m przed uczeniem, %<after>.2f m po uczeniu',
            before: before, after: after)
abort 'Polityka nie nauczyła się zadania' if FRAMES >= 40_000 && after > 0.3 * before
