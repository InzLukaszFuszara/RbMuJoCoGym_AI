# frozen_string_literal: true

require 'open3'
require 'rbconfig'
require 'tmpdir'

require_relative 'test_helper'

# Obrazy rysowane w pamięci przez OSMesa.
class RenderingTest < GymTest
  Rendering = Gym::Rendering
  # Mesa rysuje na procesorze i na ARM64 trochę inaczej zaokrągla kolory niż na x86_64, gdzie powstały wzorce.
  COLOR_TOLERANCE = RbConfig::CONFIG['host_cpu'].match?(/arm|aarch/) ? 1.5 : 1.0
  IMAGES = JSON.parse(File.read(File.join(__dir__, 'fixtures', 'images.json')))

  def setup
    Rendering::GLContext.create(8, 8).close
  rescue Gym::RenderingError => e
    skip e.message
  end

  def teardown = ENV['MUJOCO_GL'] = 'osmesa'

  # Średnie z kwadratów, takie jak we wzorcu.
  def blocks(image)
    size = IMAGES['block']
    count = 480 / size
    image.to(:float64).reshape([count, size, count, size, -1]).mean([1, 3])
  end

  IMAGES['images'].each do |expected|
    define_method(:"test_#{expected['mode']}_of_#{expected['id']}_equals_the_original") do
      with_env(expected['id'], render_mode: expected['mode']) do |env|
        env.reset(seed: IMAGES['seed'])
        IMAGES['steps'].times { |step| env.step(Reference.action(step, env.action_space.low.size)) }
        pairs = floats(blocks(env.render)).zip(floats(expected['blocks']))
        difference = pairs.map { |actual, original| (actual - original).abs }.max

        assert_operator difference, :<=, expected['mode'] == 'rgb_array' ? COLOR_TOLERANCE : 1e-3
      end
    end
  end

  def test_shapes_and_types_of_all_modes
    with_env('FetchReach-v4', width: 64, height: 48) do |env|
      env.reset(seed: 0)
      color = env.render('rgb_array')
      depth = env.render(:depth_array)

      assert_equal [[48, 64, 3], :uint8], [color.sizes, color.dtype]
      assert_equal [[48, 64], :float32], [depth.sizes, depth.dtype]
      assert_operator depth.min.item, :>=, 0.0
      assert_operator depth.max.item, :<=, 1.0
      assert_equal([color, depth].map(&:to_bytes), env.render('rgbd_tuple').map(&:to_bytes))
    end
  end

  def test_rendering_does_not_change_the_simulation
    %w[FetchPush-v4 HandReach-v3 HandManipulateBlock_ContinuousTouchSensors-v1 AntMaze_UMaze-v5].each do |id|
      states = [false, true].map do |render|
        with_env(id, width: 16, height: 16) do |env|
          env.reset(seed: 1)
          4.times do |step|
            env.step(Reference.action(step, env.action_space.low.size))
            env.render('rgb_array') if render
          end
          floats(env.observation[:observation])
        end
      end

      assert_equal(*states, id)
    end
  end

  def test_goal_marker_moves_with_the_goal
    with_env('FetchReach-v4', render_mode: 'rgb_array', width: 120, height: 120) do |env|
      images = [0, 1].map do |seed|
        env.reset(seed: seed)
        env.unwrapped.simulation.reset_data
        env.render.to_bytes
      end

      refute_equal(*images)
    end
  end

  def test_two_environments_do_not_share_the_image
    with_env('HalfCheetah-v5', width: 60, height: 60) do |cheetah|
      cheetah.reset(seed: 0)
      before = cheetah.render('rgb_array').to_bytes
      with_env('Reacher-v5', width: 90, height: 30) do |reacher|
        reacher.reset(seed: 0)

        refute_equal before, reacher.render('rgb_array').to_bytes
        assert_equal before, cheetah.render('rgb_array').to_bytes
      end

      assert_equal before, cheetah.render('rgb_array').to_bytes
    end
  end

  def test_model_camera_by_name_and_number
    images = [{ camera_name: 'head_camera_rgb' }, { camera_id: 0 }, {}].map do |camera|
      with_env('FetchReach-v4', render_mode: 'rgb_array', width: 60, height: 60, **camera) do |env|
        env.reset(seed: 0)
        env.render.to_bytes
      end
    end

    assert_equal images[0], images[1]
    refute_equal images[1], images[2]
  end

  def test_tracking_camera_follows_the_robot
    offsets = [{}, { trackbodyid: 1 }].map do |config|
      with_env('HalfCheetah-v5', width: 60, height: 60, default_camera_config: config) do |env|
        env.reset(seed: 0)
        first = env.render('rgb_array').to(:float64)
        state = env.simulation.qpos.to_a
        state[0] += 4.0
        env.set_state(state, env.simulation.qvel.to_a)
        (env.render('rgb_array').to(:float64) - first).abs.mean.item
      end
    end

    # Kamera swobodna gubi robota z oczu, a podążająca pokazuje prawie to samo.
    assert_operator offsets[1], :<, offsets[0]
  end

  def test_multi_agent_environment
    env = Gym.make_multi_agent('HalfCheetah', '2x3', render_mode: 'rgb_array', width: 32, height: 32)
    env.reset(seed: 0)

    assert_equal [32, 32, 3], env.render.sizes
  ensure
    env&.close
  end

  def test_pixel_observation
    { 'rgb_array' => 3, 'depth_array' => 1, 'rgbd_tuple' => 4 }.each do |mode, channels|
      env = Gym::Wrappers::PixelObservation.new(Gym.make('Reacher-v5', render_mode: mode, width: 20, height: 10))
      observation, = env.reset(seed: 0)

      assert_equal %i[observation pixels], observation.keys
      assert_equal [channels, 10, 20], observation[:pixels].sizes
      assert_equal [channels, 10, 20], env.observation_space.spaces[:pixels].shape
      assert_operator observation[:pixels].max.item, :<=, 1.0
      assert_equal [channels, 10, 20], env.step([0.1, 0.1]).first[:pixels].sizes
    ensure
      env&.close
    end
    with_env('Reacher-v5') { |env| assert_raises(ArgumentError) { Gym::Wrappers::PixelObservation.new(env) } }
  end

  def test_wrong_options
    assert_raises(ArgumentError) { Gym.make('FetchReach-v4', render_mode: 'ascii') }
    assert_raises(ArgumentError) { Gym.make('FetchReach-v4', camera_id: 0, camera_name: 'x') }
    assert_raises(ArgumentError) { Gym.make('FetchReach-v4', width: 0) }
    with_env('FetchReach-v4') { |env| assert_raises(ArgumentError) { env.render } }
    [{ camera_id: 99 }, { camera_name: 'none' }, { default_camera_config: { zoom: 1 } }].each do |options|
      with_env('FetchReach-v4', render_mode: 'rgb_array', **options) do |env|
        assert_raises(ArgumentError) { env.render }
      end
    end
  end

  def test_unknown_backend
    ENV['MUJOCO_GL'] = 'vulkan'

    with_env('FetchReach-v4', render_mode: 'rgb_array') { |env| assert_raises(Gym::RenderingError) { env.render } }
  end

  def test_render_after_close
    env = Gym.make('Reacher-v5', render_mode: 'rgb_array', width: 16, height: 16)
    env.reset(seed: 0)
    env.render
    2.times { env.close }

    assert_raises(Gym::Error) { env.render }
  end

  def test_custom_environment_keeps_its_own_width
    custom = Class.new(Gym::Env) do
      attr_reader :width

      def initialize(width:)
        super()
        @width = width
      end
    end
    Gym.register('CustomWidth-v0', custom)

    assert_equal 7, Gym.make('CustomWidth-v0', width: 7).width
  end

  def test_png
    image = RbTorchAI.tensor([[[255, 0, 0], [0, 255, 0]], [[0, 0, 255], [1, 2, 3]]], dtype: :uint8)
    Dir.mktmpdir do |directory|
      path = File.join(directory, 'image.png')
      Rendering.save_png(image, path)
      data = File.binread(path)

      assert_equal "\x89PNG\r\n\x1A\n".b, data[0, 8]
      assert_equal [2, 2], data[16, 8].unpack('NN')
      size = data[33, 4].unpack1('N')

      assert_equal "\0\xFF\0\0\0\xFF\0\0\0\0\xFF\1\2\3".b, Zlib.inflate(data[41, size])
    end
  end
end

# Każdy przypadek działa w osobnym procesie, bo proces może używać albo OSMesa, albo EGL i GLFW.
class BackendTest < GymTest
  PRELUDE = <<~RUBY
    require 'rbmujocogym_ai'
    Gym = RbMuJoCoGymAI

    def image
      env = Gym.make('Reacher-v5', render_mode: 'rgb_array', width: 32, height: 32)
      env.reset(seed: 0)
      env.render.sizes
    ensure
      env&.close
    end

    def window
      env = Gym.make('HalfCheetah-v5', render_mode: 'human', width: 100, height: 80, max_episode_steps: false)
      env.reset(seed: 0)
      start = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      10.times { env.step([0.1] * 6) }
      raise 'too fast' if Process.clock_gettime(Process::CLOCK_MONOTONIC) - start < 9 * env.dt
      raise 'an image in the human mode' unless env.render.nil?
    ensure
      2.times { env&.close }
    end
  RUBY

  # Obsługę okna myszą i klawiaturą sprawdza tools/visual_window.rb według VISUAL.md.
  def test_window_draws_every_step_at_the_speed_of_the_simulation
    need 'glfw'

    assert_runs 'window'
  end

  def test_window_and_images_in_one_process
    need 'glfw'

    assert_runs 'image; window; image'
  end

  def test_window_when_the_variable_selects_osmesa
    need 'glfw'

    assert_runs 'window; image', 'MUJOCO_GL' => 'osmesa'
  end

  def test_osmesa_is_found_without_the_variable
    need 'osmesa'

    assert_runs 'image', 'MUJOCO_EGL_DEVICE_ID' => '99', 'DISPLAY' => nil, 'WAYLAND_DISPLAY' => nil
  end

  def test_mixing_osmesa_with_a_window_is_an_error
    need 'osmesa'
    need 'glfw'

    assert_runs <<~RUBY, 'MUJOCO_GL' => 'osmesa'
      image
      begin
        window
      rescue Gym::RenderingError
        image
        exit
      end
      raise 'no error'
    RUBY
  end

  private

  def need(backend)
    Gym::Rendering::GLContext.create(8, 8, backend: backend).close
  rescue Gym::RenderingError => e
    skip e.message
  end

  def assert_runs(code, environment = {})
    command = [RbConfig.ruby, '-W0', *$LOAD_PATH.map { |path| "-I#{path}" }, '-e', PRELUDE + code]
    output, status = Open3.capture2e({ 'MUJOCO_GL' => nil }.merge(environment), *command)

    assert_predicate status, :success?, output
  end
end
