# frozen_string_literal: true

# Dłoń Adroit uczy się otwierać drzwi wyłącznie z gotowego zbioru danych w formacie Minari (RbTorchRL_AI).
# ruby -Ilib examples/offline_adroit.rb [liczba_kroków_uczenia] [zbiór] [środowisko]
#
# zbiór: identyfikator Minari albo katalog. Prawdziwy zbiór demonstracji człowieka pobiera polecenie
# minari download D4RL/door/human-v2. Bez tego argumentu przykład sam zbiera dane w tmp/door-plan-v0: szuka
# metodą CEM ciągu akcji, który otwiera drzwi, i powtarza go z zakłóceniami z różnych stanów początkowych.
# Zmienna SEED ustala ziarno; od niego zależy, jak długo trwa szukanie ruchu.
# środowisko: identyfikator używany do oceny, jeśli zbiór powstał w innej wersji środowiska.
require 'rbmujocogym_ai/torchrl'
require 'rbmujocogym_ai/datasets'

RL = RbTorchRLAI
Gym = RbMuJoCoGymAI
UPDATES = Integer(ARGV.fetch(0, 4000))
DATASET = ARGV.fetch(1, 'tmp/door-plan-v0')
TRIALS = 96

$stdout.sync = true
SEED = Integer(ENV.fetch('SEED', 1))
RbTorchAI.manual_seed(SEED)
RbTorchAI.set_num_threads(4)

# Szuka ciągu akcji metodą CEM (Cross-Entropy Method): losuje ciągi, wybiera najlepsze i przesuwa do nich rozkład.
# Ciąg to akcje co KNOT kroków, a pomiędzy nimi akcja zmienia się liniowo.
class Planner
  LENGTH = 100
  KNOT = 10
  CANDIDATES = 48
  ELITE = 8

  attr_reader :env

  def initialize(id, seed: 1)
    @random = Gym::Generator.new(seed)
    @noise = Gym::Generator.new(seed + 1000)
    @env = Gym::VectorEnv.new(CANDIDATES) do
      Gym::Datasets::Recorder.new(Gym.make(id, max_episode_steps: LENGTH))
    end
    @size = env.single_action_space.low.size
    @mean = Array.new(((LENGTH / KNOT) + 1) * @size, 0.0)
    @deviation = Array.new(@mean.size, 0.5)
    @best = []
  end

  def improve(seed)
    plans = Array.new(CANDIDATES) { sample(@deviation, @random) }
    plans[0, @best.size] = @best
    returns = run(plans, seed)
    elite = plans.zip(returns).max_by(ELITE, &:last).map(&:first)
    # Najlepsze ciągi są sprawdzane jeszcze raz z innymi stanami początkowymi.
    @best = elite.first(ELITE / 2)
    elite.transpose.each_with_index { |values, index| adapt(index, values) }
    returns.sum / CANDIDATES
  end

  # Powtarza znaleziony ciąg z zakłóceniami o różnej sile i zwraca nagrane epizody.
  def demonstrate(seed)
    env.envs.each { |recorder| recorder.episodes.clear }
    run(Array.new(CANDIDATES) { |index| sample([0.2 * index / CANDIDATES] * @mean.size, @noise) }, seed)
    env.envs.flat_map(&:episodes)
  end

  private

  def sample(deviation, random)
    @mean.zip(deviation).map { |mean, scale| (mean + (scale * random.normal)).clamp(-1.0, 1.0) }
  end

  def adapt(index, values)
    mean = values.sum / values.size
    deviation = Math.sqrt(values.sum { |value| (value - mean)**2 } / values.size)
    @mean[index] = (0.2 * @mean[index]) + (0.8 * mean)
    @deviation[index] = (0.3 * @deviation[index]) + (0.7 * deviation) + 0.02
  end

  def run(plans, seed)
    env.reset(seed: seed)
    plans = plans.map { |plan| plan.each_slice(@size).to_a }
    rewards = Array.new(LENGTH) { |step| env.step(plans.map { |plan| action(plan, step) })[1] }
    Gym::Tensors.floats(RbTorchAI.stack(rewards, 0).sum([0]))
  end

  def action(plan, step)
    index, rest = step.divmod(KNOT)
    part = rest.fdiv(KNOT)
    plan[index].zip(plan[index + 1]).map { |from, to| from + (part * (to - from)) }
  end
end

# Udział epizodów, w których drzwi były otwarte.
def solved(episodes)
  episodes.count { |episode| (episode.infos || {})[:success]&.any&.item }.fdiv(episodes.size)
end

# Szuka ruchu, aż otwiera on drzwi w 35% prób z zakłóceniami, a potem nagrywa 5 serii prób.
def collect(directory, limit: 100, rounds: 5)
  planner = Planner.new('AdroitHandDoor-v2', seed: SEED)
  limit.times do |index|
    planner.improve(index * 1000)
    next unless (index % 5) == 4

    share = solved(planner.demonstrate((index * 1000) + 500))
    puts "Szukanie ruchu, próba #{index + 1}: udane #{(100 * share).round}%"
    break if share >= 0.35
  end
  episodes = Array.new(rounds) { |index| planner.demonstrate((limit + index) * 1000) }.flatten
  FileUtils.mkdir_p(File.dirname(directory))
  Gym::Datasets.save('door-plan-v0', episodes, env: planner.env.envs.first, directory: directory,
                                               algorithm_name: 'CEM z zakłóceniami')
ensure
  planner&.env&.close
end

collect(DATASET) if ARGV[1].nil? && !File.exist?(DATASET)
dataset = Gym::Datasets.open(DATASET)
puts "Zbiór: #{dataset.size} epizodów, #{dataset.total_steps} kroków, udane #{(100 * solved(dataset.to_a)).round}%, " \
     "średnia suma nagród #{(dataset.sum(&:return) / dataset.size).round}"

data = Gym::TorchRL.transitions(dataset)
MEAN = data[:observation].mean([0])
DEVIATION = (data[:observation] - MEAN).square.mean([0]).sqrt.clamp_min(1e-2)
# Obserwacja o podobnej skali we wszystkich wymiarach.
SCALE = ->(observation) { ((observation.to(:float32) - MEAN) / DEVIATION).clamp(-5, 5) }
data[:observation] = SCALE.call(data[:observation])
data[:next, :observation] = SCALE.call(data[:next, :observation])
# TanhNormal nie obejmuje samych granic akcji, a duże nagrody utrudniają uczenie krytyka.
data[:action] = data[:action].clamp(-0.99, 0.99)
data[:next, :reward] = data[:next, :reward] * 0.1
ACTIONS = data[:action].sizes.last
buffer = RL::Data::ReplayBuffer.new(storage: RL::Data::LazyTensorStorage.new(dataset.total_steps), batch_size: 256)
buffer.extend(data)

def mlp(inputs, outputs)
  RL::Modules::MLP.new(in_features: inputs, out_features: outputs, num_cells: [256, 256], activation: :relu)
end

def gaussian_actor
  network = RL::Modules::Sequential.new(mlp(MEAN.numel, 2 * ACTIONS), RL::Modules::NormalParamExtractor.new)
  parameters = RL::Modules::TensorDictModule.new(network, in_keys: [:observation], out_keys: %i[loc scale])
  RL::Modules::ProbabilisticActor.new(parameters, in_keys: %i[loc scale],
                                                  distribution_class: RL::Modules::Distributions::TanhNormal,
                                                  distribution_options: { low: -1.0, high: 1.0, tanh_loc: true })
end

def train(loss, buffer, updater = nil)
  optimizer = RbTorchAI::Optim::Adam.new(loss.parameters, lr: 1e-3)
  UPDATES.times do |index|
    losses = loss.call(buffer.sample)
    optimizer.zero_grad
    loss.total(losses).backward
    optimizer.step
    updater&.step
    GC.start if (index % 100).zero?
  end
end

# Odsetek udanych epizodów i średnia suma nagród ze stanów początkowych, których nie ma w zbiorze.
def evaluate(name, actor, dataset)
  options = ARGV[2] ? { id: ARGV[2] } : {}
  env = Gym::VectorEnv.new(TRIALS, autoreset: :disabled) { dataset.make_env(**options) }
  steps = dataset.env_spec.max_episode_steps
  RbTorchAI::NoGradGuard.new do
    RL::Modules.with_exploration_type(:deterministic) do
      observations, = env.reset(seed: 1_000_000)
      solved = Array.new(TRIALS, false)
      rewards = Array.new(steps) do
        input = RL::TensorDict.new({ observation: SCALE.call(observations) }, [TRIALS])
        observations, reward, _, _, infos = env.step(actor.call(input)[:action])
        infos.each_with_index { |info, index| solved[index] ||= info[:success] }
        reward
      end
      mean = RbTorchAI.stack(rewards, 0).sum([0]).mean.item
      puts "#{name}: udane #{(100.0 * solved.count(true) / TRIALS).round}%, średnia suma nagród #{mean.round}"
    end
  end
ensure
  env&.close
end

# Klonowanie zachowania naśladuje cały zbiór, także nieudane próby.
cloned = gaussian_actor
train(RL::Objectives::BCLoss.new(cloned), buffer)
evaluate('Klonowanie zachowania', cloned, dataset)

# IQL częściej naśladuje akcje lepsze od przeciętnych.
actor = gaussian_actor
qvalue = RL::Modules::ValueOperator.new(mlp(MEAN.numel + ACTIONS, 1), in_keys: %i[observation action])
value = RL::Modules::ValueOperator.new(mlp(MEAN.numel, 1))
loss = RL::Objectives::IQLLoss.new(actor, qvalue, value, expectile: 0.8, temperature: 0.3)
loss.make_value_estimator(:td0, gamma: 0.95)
train(loss, buffer, RL::Objectives::SoftUpdate.new(loss, tau: 0.005))
evaluate('IQL', actor, dataset)
