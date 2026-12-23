# frozen_string_literal: true

# Powtarza epizody zbioru Minari i wypisuje różnice względem zapisu.
# ruby -Ilib tools/replay_dataset.rb ZBIÓR [ŚRODOWISKO] [LICZBA_EPIZODÓW]
require 'rbmujocogym_ai/datasets'

name, id, count = ARGV
abort 'Podaj zbiór: identyfikator Minari albo katalog' unless name

dataset = RbMuJoCoGymAI::Datasets.open(name)
puts dataset.inspect, "Środowisko w zbiorze: #{dataset.env_spec.id} #{dataset.env_spec.kwargs}"
first = dataset.first
puts "Epizod 0: ziarno #{first.seed.inspect}, opcje #{first.options&.keys.inspect}, info #{first.infos&.keys.inspect}"
env = dataset.make_env(id: id)
dataset.first(Integer(count || 5)).each do |episode|
  result = RbMuJoCoGymAI::Datasets.replay(episode, env)
  puts format('Epizod %<id>d: %<steps>d z %<total>d kroków, różnica po reset %<initial>.1e, obserwacji %<state>.1e, ' \
              'nagród %<reward>.1e', id: episode.id, steps: result.steps, total: episode.total_steps,
                                     initial: result.initial_error, state: result.observation_error,
                                     reward: result.reward_error)
end
env.close
