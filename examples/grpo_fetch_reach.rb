# frozen_string_literal: true

# Model językowy steruje ramieniem Fetch: dostaje opis kierunku do celu i pisze litery poleceń (RbTransformersRL_AI).
# SFT uczy najpierw samych liter poleceń, a GRPO nagradza odpowiedzi, po których chwytak jest bliżej celu.
# ruby -Ilib examples/grpo_fetch_reach.rb [liczba_kroków_uczenia]
require 'rbmujocogym_ai'
require 'rbtransformersrl_ai'

TRL = RbTransformersRLAI
UPDATES = Integer(ARGV.fetch(0, 150))
AXES = 'xyz'
# Mała litera przesuwa chwytak wzdłuż osi w przód, wielka w tył.
COMMANDS = AXES.chars.each_with_index.flat_map do |axis, index|
  { axis => 1.0, axis.upcase => -1.0 }.map { |letter, value| [letter, Array.new(4) { |i| i == index ? value : 0.0 }] }
end.to_h.freeze
LENGTH = 3
# Kara w centymetrach za każdy brakujący albo nieznany znak. Bez niej model wolałby nic nie robić.
PENALTY = 5.0

RbTorchAI.manual_seed(0)
RbTorchAI.set_num_threads(1)
ENVIRONMENT = RbMuJoCoGymAI.make('FetchReach-v4', max_episode_steps: false)

def distance(observation)
  RbMuJoCoGymAI::Tensors.distance(observation[:achieved_goal], observation[:desired_goal])
end

# Opis celu wylosowanego dla ziarna: znak przesunięcia w każdej osi, np. "x+y-z+:".
def describe(seed)
  observation, = ENVIRONMENT.reset(seed: seed)
  offset = RbMuJoCoGymAI::Tensors.floats(observation[:desired_goal] - observation[:achieved_goal])
  "#{AXES.chars.zip(offset).map { |axis, value| "#{axis}#{value.positive? ? '+' : '-'}" }.join}:"
end

# O ile centymetrów polecenia przybliżyły chwytak do celu.
def progress(text, seed)
  observation, = ENVIRONMENT.reset(seed: seed)
  start = finish = distance(observation)
  text.each_char.filter_map { |letter| COMMANDS[letter] }.each do |action|
    observation, = ENVIRONMENT.step(action)
    finish = distance(observation)
  end
  100 * (start - finish)
end

tokenizer = TRL::Tokenization::ByteTokenizer.new
model = TRL::Models::CausalLM.new(
  TRL::Models::TransformerConfig.new(vocab_size: tokenizer.vocab_size, hidden_size: 64, num_hidden_layers: 2,
                                     num_attention_heads: 4)
)
# Losowe polecenia: model poznaje ich zapis, ale nie wie jeszcze, które prowadzą do celu.
random = Random.new(0)
prompts = Array.new(256) { |seed| { prompt: describe(seed), seed: seed } }
TRL::SFTTrainer.new(
  model: model, tokenizer: tokenizer,
  args: TRL::SFTConfig.new(max_steps: 60, learning_rate: 3e-3, per_device_train_batch_size: 32),
  train_dataset: prompts.map do |row|
    { prompt: row[:prompt], completion: Array.new(LENGTH) { COMMANDS.keys.sample(random: random) }.join }
  end
).train

trainer = TRL::GRPOTrainer.new(
  model: model, tokenizer: tokenizer,
  args: TRL::GRPOConfig.new(max_steps: UPDATES, learning_rate: 5e-3, per_device_train_batch_size: 64,
                            num_generations: 8, max_completion_length: LENGTH, logging_steps: 10),
  train_dataset: prompts,
  reward_funcs: {
    postep: lambda do |completions:, seed:|
      completions.zip(seed).map do |text, number|
        progress(text, number) - (PENALTY * (LENGTH - text.count(COMMANDS.keys.join)))
      end
    end
  }
)

# Średni postęp dla celów, których nie było w uczeniu.
evaluate = lambda do
  results = (10_000...10_040).map do |seed|
    ids = model.generate(tokenizer.encode(describe(seed)).ids, max_new_tokens: LENGTH, temperature: 0.0,
                                                               eos_token_id: tokenizer.eos_token_id)
    progress(tokenizer.decode(ids), seed)
  end
  results.sum / results.size
end

before = evaluate.call
puts 'Uczenie GRPO'
trainer.train
trainer.log_history.each { |entry| puts format('krok %<step>3d: nagroda %<reward>.2f', entry) if entry[:reward] }
after = evaluate.call
puts(trainer.completions.first(3).map { |sample| "#{sample[:prompt]} #{sample[:completion]}" })
puts format('Nowe cele: chwytak bliżej o %<before>.1f cm po SFT i %<after>.1f cm po GRPO',
            before: before, after: after)
ENVIRONMENT.close
abort 'Model nie nauczył się zadania' if UPDATES >= 150 && after < before + 3
