# frozen_string_literal: true

require_relative 'lib/rbmujocogym_ai/version'

Gem::Specification.new do |spec|
  spec.name = 'rbmujocogym_ai'
  spec.version = RbMuJoCoGymAI::VERSION
  spec.authors = ['Łukasz Fuszara']
  spec.summary = 'Środowiska robotyczne do uczenia ze wzmocnieniem w Ruby: port Gymnasium-Robotics na MuJoCo.'
  spec.description = 'Fetch, Shadow Hand, Adroit Hand, Franka Kitchen, labirynty i MaMuJoCo z interfejsem Gymnasium. ' \
                     'Symulację liczy gem rb_mujoco, a obserwacje i nagrody są tensorami rbtorch_ai. Opcjonalnie: ' \
                     'uczenie z rbtorchrl_ai i węzeł ROS 2 z rbros2.'
  spec.homepage = 'https://github.com/InzLukaszFuszara/RbMuJoCoGym_AI'
  # Kod, licencje oryginału oraz modele robotów.
  spec.licenses = %w[GPL-3.0-only MIT Apache-2.0]
  spec.required_ruby_version = '>= 3.1'
  spec.metadata = {
    'source_code_uri' => spec.homepage,
    'changelog_uri' => "#{spec.homepage}/blob/main/CHANGELOG.md",
    'bug_tracker_uri' => "#{spec.homepage}/issues",
    'rubygems_mfa_required' => 'true'
  }

  spec.files = Dir['lib/**/*.rb', 'assets/**/*', 'examples/*.rb', 'LICENSES/*', '*.md', '.yardopts', base: __dir__]
               .select { |path| File.file?(File.join(__dir__, path)) }
  spec.require_paths = ['lib']

  spec.add_dependency 'rb_mujoco', '~> 1.0'
  spec.add_dependency 'rbtorch_ai', '~> 2.11'
end
