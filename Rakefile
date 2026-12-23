# frozen_string_literal: true

require 'bundler/gem_tasks'
require 'minitest/test_task'
require 'rubocop/rake_task'

Minitest::TestTask.create(:test) do |task|
  task.test_globs = ['test/**/*_test.rb']
  # Ostrzeżenia o ponownych definicjach pochodzą z rbtorch_ai.
  task.warning = false
end

RuboCop::RakeTask.new

desc 'Uczy polityki ze wszystkich przykładów (kilka minut)'
task :examples do
  Dir['examples/*.rb'].each { |path| sh({ 'RBROS2_BACKEND' => 'emulator' }, 'ruby', '-Ilib', path) }
end

desc 'Tworzy dokumentację klas w tmp/docs i sprawdza, czy niczego w niej nie brakuje'
task :docs do
  sh 'yard', 'doc', '--no-cache'
  sh 'yard', 'stats', '--list-undoc', '--no-cache', '--no-private'
end

task default: %i[test rubocop]
