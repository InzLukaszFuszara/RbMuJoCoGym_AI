# frozen_string_literal: true

# Sprawdza zainstalowany gem, a nie kod z repozytorium: ruby tools/check_install.rb (z innego katalogu, bez Bundlera).
require 'rbmujocogym_ai'

path = $LOADED_FEATURES.grep(/rbmujocogym_ai\.rb\z/).first
abort "Wczytano kod spoza gemów: #{path}" unless path.include?('/gems/')

RbMuJoCoGymAI.env_ids.each do |id|
  env = RbMuJoCoGymAI.make(id)
  RbMuJoCoGymAI.check_env(env, steps: 3)
  env.close
end
puts "Ruby #{RUBY_VERSION}, rbmujocogym_ai #{RbMuJoCoGymAI::VERSION}: #{RbMuJoCoGymAI.env_ids.size} środowisk działa"
