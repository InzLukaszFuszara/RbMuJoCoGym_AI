# frozen_string_literal: true

source 'https://rubygems.org'

gemspec

gem 'minitest', '~> 5.20'
gem 'rake', '~> 13.0'
gem 'rubocop', '~> 1.93', require: false

# Przykłady i testy połączeń. Gema rbtorchrl_ai nie ma jeszcze na rubygems.org.
gem 'rbtorchrl_ai', git: 'https://github.com/InzLukaszFuszara/RbTorchRL_AI'
gem 'rbtransformersrl_ai', '~> 1.1'

# Warstwa ROS 2 bez instalacji ROS 2. Prawdziwy ROS 2: ROS2=1 bundle install.
gem 'rbros2', '~> 1.3' if ENV['ROS2']
gem 'rbros2_emulator', '~> 0.1' if RUBY_VERSION >= '3.2'
