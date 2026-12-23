# frozen_string_literal: true

require 'tmpdir'

require 'test_helper'
require 'rbmujocogym_ai/datasets'

class DatasetsTest < GymTest
  Datasets = Gym::Datasets
  # Zbiory zapisane przez Minari w Pythonie, patrz tools/minari_fixtures.py.
  FIXTURES = File.join(__dir__, 'fixtures', 'minari')

  def setup
    Datasets::HDF5.open(File.join(FIXTURES, 'door-v0', 'data', 'main_data.hdf5'), &:keys)
  rescue Gym::Error => e
    raise unless e.message.include?('need the HDF5 library')

    skip e.message
  end

  def record(id, episodes: 2, steps: 6, **options)
    env = Datasets::Recorder.new(Gym.make(id, max_episode_steps: steps))
    env.action_space.seed(0)
    episodes.times do |seed|
      env.reset(seed: seed, options: options.empty? ? nil : options)
      steps.times { env.step(env.action_space.sample) }
    end
    yield env
  ensure
    env&.close
  end

  def in_directory
    Dir.mktmpdir do |root|
      previous = ENV.fetch('MINARI_DATASETS_PATH', nil)
      ENV['MINARI_DATASETS_PATH'] = root
      yield root
    ensure
      ENV['MINARI_DATASETS_PATH'] = previous
    end
  end

  def replay(dataset)
    env = dataset.make_env
    dataset.map { |episode| Datasets.replay(episode, env) }
  ensure
    env&.close
  end

  # Zbiory z Pythona: Adroit, labirynt i kuchnia. Te same ziarna i akcje dają w gemie ten sam przebieg.
  { 'door-v0' => 'AdroitHandDoor-v2', 'point-v0' => 'PointMaze_UMaze-v3',
    'kitchen-v0' => 'FrankaKitchen-v1' }.each do |name, id|
    define_method(:"test_replay_of_python_dataset_#{name}") do
      dataset = Datasets.open(File.join(FIXTURES, name))
      assert_equal id, dataset.env_spec.id
      assert_equal dataset.total_steps, dataset.sum(&:total_steps)
      results = replay(dataset)
      assert_equal 2, results.size
      results.zip(dataset.to_a) do |result, episode|
        assert_equal episode.total_steps, result.steps
        assert result.match?(tolerance: 1e-9), result.inspect
      end
    end
  end

  def test_episode_of_python_dataset
    dataset = Datasets.open(File.join(FIXTURES, 'point-v0'))
    episode = dataset[-1]

    assert_equal [1, 1, { reset_cell: [1, 1] }], [episode.id, episode.seed, episode.options]
    assert_equal [%i[achieved_goal desired_goal observation], [11, 4], [10, 2], [10]],
                 [episode.observations.keys.sort, episode.observations[:observation].sizes, episode.actions.sizes,
                  episode.rewards.sizes]
    assert_equal %i[float32 float64 bool], [episode.actions, episode.rewards, episode.truncations].map(&:dtype)
    assert_equal ([false] * 9) + [true], list(episode.truncations)
    assert_equal [11], episode.infos[:success].sizes
    refute_predicate episode, :terminated?
    assert_raises(IndexError) { dataset[2] }
  end

  def test_spaces_of_python_dataset
    dataset = Datasets.open(File.join(FIXTURES, 'kitchen-v0'))
    with_env('FrankaKitchen-v1') do |env|
      assert_equal env.observation_space.spaces.keys.sort, dataset.observation_space.keys.sort
      assert_equal env.observation_space[:achieved_goal].keys.sort, dataset.observation_space[:achieved_goal].keys.sort
      assert_equal [env.action_space.low, env.action_space.high], [dataset.action_space.low, dataset.action_space.high]
    end
  end

  def test_recorded_dataset_replays
    in_directory do |root|
      { 'AdroitHandPen-v2' => {}, 'AntMaze_UMaze-v5' => { goal_cell: [1, 1], reset_cell: [3, 1] },
        'Humanoid-v5' => {} }.each do |id, options|
        record(id, **options) do |env|
          dataset = env.save("test/#{id.downcase.tr('_', '-')}", algorithm_name: 'losowa', author: 'test')
          assert_equal [2, 12], [dataset.size, dataset.total_steps]
          assert_equal ['losowa', ['test']], dataset.metadata.values_at('algorithm_name', 'author')
          assert_equal(options, dataset.first.options || {})
          assert(replay(dataset).all? { |result| result.match?(tolerance: 1e-12) })
          assert_empty env.episodes
        end
      end
      assert_equal %w[test/adroithandpen-v2 test/antmaze-umaze-v5 test/humanoid-v5], Datasets.ids
      assert_path_exists File.join(root, 'test', 'namespace_metadata.json')
    end
  end

  # Epizod bez ziarna można powtórzyć z zapisanego stanu.
  def test_recorded_initial_state
    in_directory do
      with_env('AdroitHandHammer-v2') do |source|
        source.reset(seed: 5)
        source.step([0.3] * 26)
        record('AdroitHandHammer-v2', episodes: 1, initial_state: source.env_state) do |env|
          dataset = env.save('hammer-v0')
          assert_equal source.env_state.keys.sort, dataset.first.options[:initial_state].keys.sort
          assert replay(dataset).first.match?(tolerance: 1e-12)
        end
      end
    end
  end

  # Przebiegi z wielu kopii środowiska naraz.
  def test_recorders_in_a_vector_env
    in_directory do
      vector = Gym::VectorEnv.new(3) { Datasets::Recorder.new(Gym.make('AdroitHandDoor-v2', max_episode_steps: 4)) }
      vector.reset(seed: 0)
      4.times { vector.step(vector.sample_actions) }
      dataset = Datasets.save('door/wsad-v0', vector.envs.flat_map(&:episodes), env: vector.envs.first)
      assert_equal [0, 1, 2], dataset.map(&:seed)
      assert(replay(dataset).all? { |result| result.match?(tolerance: 1e-6) })
    ensure
      vector&.close
    end
  end

  def test_reset_ends_the_episode
    env = Datasets::Recorder.new(Gym.make('PointMaze_UMaze-v3'))
    env.reset
    env.reset
    env.step([1.0, 0.0])
    env.reset
    episode = env.episodes.first

    assert_equal [1, 1], [env.episodes.size, episode.total_steps]
    assert_equal [true], list(episode.truncations)
    assert_kind_of Integer, episode.seed
  ensure
    env&.close
  end

  def test_replay_reports_differences
    dataset = Datasets.open(File.join(FIXTURES, 'door-v0'))
    env = dataset.make_env
    seen = []
    result = Datasets.replay(dataset[0], env, seed: 99) { |index, step| seen << [index, step.size] }

    refute_predicate result, :match?
    assert_operator result.initial_error, :>, 1e-3
    assert_equal [[0, 5], [1, 5]], seen.first(2)
  ensure
    env&.close
  end

  def test_errors
    error = assert_raises(Gym::Error) { Datasets.open('brak/zbioru-v0') }
    assert_includes error.message, 'minari download brak/zbioru-v0'
    with_env('InvertedPendulum-v5') do |env|
      recorder = Datasets::Recorder.new(env)
      assert_raises(Gym::Error) { recorder.save('pusty-v0') }
      assert_raises(Gym::ResetNeededError) { recorder.step([0.0]) }
    end
  end

  # Nieudany zapis nie zostawia katalogu, a istniejący zbiór nie jest nadpisywany.
  def test_failed_save
    in_directory do |root|
      record('InvertedPendulum-v5', episodes: 1, steps: 2) do |env|
        Dir.mkdir(File.join(root, 'b-v0'))
        assert_raises(Gym::Error) { env.save('b-v0') }
        assert_equal ['b-v0'], Dir.children(root)
        assert_equal 1, env.save('c-v0').size
      end
    end
  end

  def test_hdf5_values
    values = { 'liczby' => [1, 2], 'ziarno' => (2**64) - 1, 'ułamki' => [[0.5, 1.0], [1.5, 2.0]], 'tak' => true,
               'napis' => 'zażółć', 'napisy' => ['a', 'długi napis'], 'puste' => [] }
    Dir.mktmpdir do |root|
      path = File.join(root, 'plik.hdf5')
      Datasets::HDF5.open(path, :write) do |file|
        values.each { |key, value| file.write_attribute(key, value) }
        file.write('grupa', { bajty: RbTorchAI.ones([2, 3], dtype: :uint8), napisy: %w[ą b] })
        assert_raises(Datasets::FormatError) { file.write('zły', [[1], [1, 2]]) }
      end
      Datasets::HDF5.open(path) do |file|
        assert_equal values, file.attributes
        assert_equal %w[ą b], file.read('grupa')['napisy']
        assert_equal([:uint8, [2, 3]], file.read('grupa')['bajty'].then { |tensor| [tensor.dtype, tensor.sizes] })
        assert_raises(Gym::Error) { file.read('brak') }
      end
    end
  end
end
