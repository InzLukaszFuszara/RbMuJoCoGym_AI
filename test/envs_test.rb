# frozen_string_literal: true

require 'test_helper'

class EnvsTest < GymTest
  Maze = RbMuJoCoGymAI::Envs::Maze

  def test_fetch_reaches_the_goal
    with_env('FetchReach-v4') do |env|
      observation, = env.reset(seed: 0)
      info = {}
      50.times do
        offset = observation[:desired_goal] - observation[:achieved_goal]
        observation, reward, _, truncated, info = env.step([*floats(offset * 10.0), 0.0])
        assert_equal info[:is_success] ? 0.0 : -1.0, reward
        break if truncated
      end
      assert info[:is_success]
    end
  end

  def test_relative_control_starts_from_the_current_pose
    env = Envs::HandReachEnv.new(relative_control: true)
    env.reset(seed: 0)
    angle = env.simulation.joint_qpos('robot0:WRJ1').first
    index = env.simulation.id(:actuator, 'robot0:A_WRJ1')
    env.step([0.0] * 20)
    assert_in_delta angle, env.simulation.ctrl[index], 1e-12
  ensure
    env&.close
  end

  def test_fixed_rotation_target
    env = Envs::HandBlockEnv.new(target_position: 'fixed', target_rotation: 'fixed')
    observation, = env.reset(seed: 0)
    assert_close observation[:achieved_goal], observation[:desired_goal]
    assert env.success?(observation[:achieved_goal], observation[:desired_goal])
  ensure
    env&.close
  end

  def test_hand_options_are_checked
    assert_raises(ArgumentError) { Envs::HandBlockEnv.new(target_rotation: 'other') }
    with_env('HandManipulateBlock-v1') do |env|
      assert_raises(ArgumentError) do
        env.compute_reward([0.0] * 3, [0.0] * 3)
      end
    end
  end

  def test_log_touch_sensors
    env = Envs::HandEggEnv.new(touch_get_obs: 'log')
    values = floats(env.reset(seed: 0).first[:observation])
    assert_equal 153, values.size
    assert(values.last(92).all? { |value| value >= 0 })
  ensure
    env&.close
  end

  def test_maze_cells
    maze = Maze.new([[1, 1, 1, 1], [1, 'r', 'g', 1], [1, 1, 1, 1]], scale: 2.0, height: 0.5)
    assert_equal [[-1.0, 0.0]], maze.reset_locations
    assert_equal [[1.0, 0.0]], maze.goal_locations
    assert_equal [1, 2], maze.xy_to_cell([1.3, -0.4])
    assert_raises(ArgumentError) { maze.free_cell_to_xy([0, 0]) }
    assert_raises(ArgumentError) { maze.free_cell_to_xy([-1, 1]) }
    assert_raises(ArgumentError) { Maze.new([[1, 2]], scale: 1.0, height: 1.0) }
    assert_raises(ArgumentError) { Maze.new([[1, 1], [1]], scale: 1.0, height: 1.0) }
  end

  def test_maze_reset_options
    with_env('PointMaze_UMaze-v3', position_noise_range: 0.0) do |env|
      observation, info = env.reset(seed: 0, options: { goal_cell: [1, 1], reset_cell: [3, 1] })
      assert_close [-1.0, 1.0], observation[:desired_goal]
      assert_close [-1.0, -1.0], observation[:achieved_goal]
      refute info[:success]
      assert_raises(ArgumentError) { env.reset(options: { goal_cell: [0, 0] }) }
    end
  end

  def test_maze_episode_ends_in_the_goal
    options = { goal_cell: [1, 1], reset_cell: [1, 1] }
    with_env('PointMaze_UMaze-v3', continuing_task: false) do |env|
      env.reset(seed: 0, options: options)
      _, reward, terminated, = env.step([0.0, 0.0])
      assert_equal [1.0, true], [reward, terminated]
    end
    with_env('PointMaze_UMaze-v3', reset_target: true) do |env|
      before, = env.reset(seed: 0, options: options)
      env.step([0.0, 0.0])
      observation, reward, terminated, = env.step([0.0, 0.0])
      assert_equal [0.0, false], [reward, terminated]
      refute_equal floats(before[:desired_goal]), floats(observation[:desired_goal])
    end
  end

  def test_maze_without_a_free_start
    env = Envs::PointMazeEnv.new(maze_map: [[1, 1, 1], [1, 'c', 1], [1, 1, 1]])
    assert_raises(Gym::Error) { env.reset(seed: 0) }
  ensure
    env&.close
  end

  def test_ant_terminates_when_it_falls
    env = Envs::AntEnv.new
    env.reset(seed: 0)
    assert_predicate env, :healthy?
    positions = env.simulation.qpos.to_a
    positions[2] = 5.0
    env.set_state(positions, env.simulation.qvel.to_a)
    assert env.step([0.0] * 8)[2]
  ensure
    env&.close
  end

  RbMuJoCoGymAI::Registration::ADROIT.each_key do |name|
    define_method(:"test_adroit_#{name}_state") do
      with_env("AdroitHand#{name}-v2") do |env|
        env.reset(seed: 1)
        5.times { env.step(Array.new(env.action_space.low.size, 0.3)) }
        state = env.env_state
        env.simulation.forward
        expected = floats(env.observation)
        env.reset(seed: 2)
        observation, = env.reset(options: { initial_state: state })
        assert_close expected, observation
        assert_raises(ArgumentError) { env.reset(options: { initial_state: state.except(:qpos) }) }
      end
    end
  end

  def test_kitchen_tasks
    with_env('FrankaKitchen-v1', tasks_to_complete: ['microwave', 'light switch']) do |env|
      observation, info = env.reset(seed: 0)
      assert_equal ['microwave', 'light switch'], info[:tasks_to_complete]
      assert_equal [1], observation[:achieved_goal]['microwave'].sizes
      open_microwave(env)
      _, reward, terminated, _, info = env.step([0.0] * 9)
      assert_equal [1.0, false], [reward, terminated]
      assert_equal ['microwave'], info[:step_task_completions]
      assert_equal ['light switch'], info[:tasks_to_complete]
      assert_equal 0.0, env.step([0.0] * 9)[1]
    end
    assert_raises(ArgumentError) { Gym.make('FrankaKitchen-v1', tasks_to_complete: ['dishes']) }
  end

  def test_kitchen_ends_after_the_last_task
    with_env('FrankaKitchen-v1', tasks_to_complete: ['microwave']) do |env|
      env.reset(seed: 0)
      open_microwave(env)
      assert env.step([0.0] * 9)[2]
      _, info = env.reset
      assert_equal ['microwave'], info[:tasks_to_complete]
      assert_empty info[:episode_task_completions]
    end
  end

  private

  def open_microwave(env) = env.simulation.qpos[22] = -0.75
end
