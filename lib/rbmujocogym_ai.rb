# frozen_string_literal: true

require 'delegate'
require 'rb_mujoco'
require 'rbtorch_ai'
require 'rbtorch_ai/bytes'

require_relative 'rbmujocogym_ai/version'
require_relative 'rbmujocogym_ai/errors'

# Środowiska robotyczne Gymnasium-Robotics w Ruby: symulacja MuJoCo z gema rb_mujoco, tensory z rbtorch_ai.
#
#   env = RbMuJoCoGymAI.make('FetchReach-v4')
#   observation, info = env.reset(seed: 0)
#   observation, reward, terminated, truncated, info = env.step(env.action_space.sample)
module RbMuJoCoGymAI
  # Katalog z modelami i siatkami gemu.
  ASSETS = File.expand_path('../assets', __dir__)

  # Ścieżka pliku z katalogu assets gema.
  def self.asset(*parts) = File.join(ASSETS, *parts)
end

require_relative 'rbmujocogym_ai/utils/tensors'
require_relative 'rbmujocogym_ai/utils/vec'
require_relative 'rbmujocogym_ai/utils/rotations'
require_relative 'rbmujocogym_ai/utils/ziggurat'
require_relative 'rbmujocogym_ai/utils/random'
require_relative 'rbmujocogym_ai/core/spaces'
require_relative 'rbmujocogym_ai/core/env'
require_relative 'rbmujocogym_ai/core/goal_env'
require_relative 'rbmujocogym_ai/core/wrappers'
require_relative 'rbmujocogym_ai/core/registry'
require_relative 'rbmujocogym_ai/core/env_checker'
require_relative 'rbmujocogym_ai/core/engine'
require_relative 'rbmujocogym_ai/core/double_view'
require_relative 'rbmujocogym_ai/core/simulation'
require_relative 'rbmujocogym_ai/rendering'
require_relative 'rbmujocogym_ai/envs/mujoco_env'
require_relative 'rbmujocogym_ai/envs/robot_env'
require_relative 'rbmujocogym_ai/envs/fetch'
require_relative 'rbmujocogym_ai/envs/hand'
require_relative 'rbmujocogym_ai/envs/locomotion'
require_relative 'rbmujocogym_ai/envs/maze'
require_relative 'rbmujocogym_ai/envs/adroit'
require_relative 'rbmujocogym_ai/envs/kitchen'
require_relative 'rbmujocogym_ai/envs/multi_agent'
require_relative 'rbmujocogym_ai/vector'
require_relative 'rbmujocogym_ai/registration'
