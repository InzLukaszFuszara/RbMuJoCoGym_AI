# frozen_string_literal: true

require 'open3'
require 'test_helper'

# Publiczne API: wspólny interfejs środowisk, check_env, model z tekstu i dokumentacja.
class ApiTest < GymTest
  MODEL = <<~XML
    <mujoco>
      <worldbody><body><joint name="slide" type="slide"/><geom size="0.1"/></body></worldbody>
      <actuator><motor joint="slide" ctrlrange="-1 1"/></actuator>
    </mujoco>
  XML

  # Poprawne środowisko, w którym test może zepsuć jedną rzecz.
  class Slider < RbMuJoCoGymAI::Envs::MujocoEnv
    def initialize = super(MODEL, frame_skip: 1, observation_size: 2)

    def advance(action)
      simulate(action_values(action))
      [1.0, false, false, {}]
    end
  end

  # Środowisko z celem, którego nagroda nie obsługuje wsadu.
  class SingleGoal < RbMuJoCoGymAI::Envs::RobotEnv
    def initialize
      super(model_path: MODEL, action_size: 1, initial_qpos: {}, reward_type: 'dense', distance_threshold: 0.1)
    end

    def observation_values = simulation.qpos.to_a
    def achieved_goal = simulation.qpos.to_a
    def compute_reward(_achieved, _desired, _info = {}) = 0.0

    private

    def apply_action(action) = simulation.ctrl.replace(action)
    def sample_goal = [0.5]
  end

  def check(klass = Slider, &)
    env = Class.new(klass, &).new
    Gym.check_env(env)
  ensure
    env&.close
  end

  def assert_invalid(message, klass = Slider, &changes)
    error = assert_raises(Gym::InvalidEnvironmentError) { check(klass, &changes) }
    assert_match message, error.message
  end

  def test_check_env_accepts_a_correct_environment
    assert check
  end

  def test_check_env_finds_wrong_results
    assert_invalid(/must return \[observation, info\]/) { define_method(:reset) { |**| nil } }
    assert_invalid(/step must return/) { define_method(:step) { |_action| [observation, 0.0] } }
    assert_invalid(/finite number/) { define_method(:advance) { |_action| [Float::NAN, false, false, {}] } }
    assert_invalid(/terminated must be true or false/) { define_method(:advance) { |_action| [0.0, nil, false, {}] } }
    assert_invalid(/info from step/) { define_method(:advance) { |_action| [0.0, false, false, nil] } }
  end

  def test_check_env_finds_wrong_observations
    assert_invalid(/outside of observation_space/) { define_method(:observation_values) { [0.0] } }
    assert_invalid(/must be a tensor/) { define_method(:observation) { [0.0, 0.0] } }
    assert_invalid(/action_space must be a space/) { define_method(:action_space) { nil } }
  end

  def test_check_env_finds_randomness_outside_of_np_random
    assert_invalid(/same seed/) { define_method(:reset_model) { set_state([rand], [0.0]) } }
  end

  def test_check_env_requires_batched_goals
    assert_invalid(/batch of n goals/, SingleGoal)
  end

  # Po jednym środowisku z każdej klasy gema, bez klas zarejestrowanych przez inne testy.
  def test_all_environments_share_the_interface
    classes = Gym.env_ids.group_by { |id| Gym.spec(id).entry_point }
    ids = classes.select { |klass, _ids| klass.name.to_s.start_with?('RbMuJoCoGymAI::') }.values.map(&:first)
    assert_operator ids.size, :>, 20
    ids.each do |id|
      with_env(id) do |env|
        assert Gym.check_env(env, steps: 3), id
        assert_equal [env.model.nq, env.data.qpos.size], [env.simulation.qpos.size] * 2, id
        assert_in_delta env.simulation.timestep * env.frame_skip, env.dt, 1e-12, id
        assert_nil env.render_mode, id
      end
    end
  end

  def test_unknown_reward_type_has_one_message
    %w[FetchReach-v4 PointMaze_UMaze-v3 AdroitHandDoor-v2].each do |id|
      error = assert_raises(ArgumentError) { Gym.make(id, reward_type: 'other') }
      assert_match(/Unknown reward type "other", expected one of sparse, dense/, error.message)
    end
  end

  def test_model_from_text
    simulation = Gym::Simulation.new(MODEL)
    assert_equal [0.0], simulation.joint_qpos('slide')
    assert_raises(Gym::ModelError) { Gym::Simulation.new('<mujoco><wrong/></mujoco>') }
  ensure
    simulation&.close
  end

  def test_plain_env_does_not_render
    assert_nil Gym::Env.new.render_mode
    assert_raises(NotImplementedError) { Gym::Env.new.render }
  end

  # Ostrzeżenia, także o rzeczach usuwanych z Ruby, sprawdzane są tylko dla plików gema.
  def test_ruby_reports_no_warnings
    code = <<~RUBY
      %w[rbmujocogym_ai rbmujocogym_ai/datasets].each { |file| require file }
      env = RbMuJoCoGymAI.make('FetchReach-v4')
      env.reset(seed: 0)
      env.step([0.0] * 4)
      env.close
      RbMuJoCoGymAI.make_vec('PointMaze_UMaze-v3', 2, threads: 2).tap { |envs| envs.reset(seed: 0) }.close
    RUBY
    library = File.expand_path('../lib', __dir__)
    output, status = Open3.capture2e(RbConfig.ruby, '-w', '-W:deprecated', '-I', library, '-e', code)

    assert_predicate status, :success?, output
    assert_empty output.scrub.lines.grep(/warn/i).grep(/#{Regexp.escape(library)}/)
  end

  def test_everything_public_is_documented
    require 'yard'
    YARD::Logger.instance.level = YARD::Logger::ERROR
    YARD::Registry.clear
    YARD.parse(File.expand_path('../lib/**/*.rb', __dir__))
    objects = YARD::Registry.all(:module, :class, :constant, :method)
    missing = objects.select do |object|
      object.visibility == :public && !hidden?(object) && object.docstring.blank?(false)
    end
    assert_empty missing.map(&:path)
  rescue LoadError
    skip 'YARD is not installed'
  end

  def hidden?(object) = !object.root? && (object.has_tag?(:private) || hidden?(object.namespace))
end
