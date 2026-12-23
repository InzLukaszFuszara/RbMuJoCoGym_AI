# frozen_string_literal: true

module RbMuJoCoGymAI
  module Datasets
    # Zapisuje nowy zbiór, który potrafi wczytać także Minari w Pythonie.
    #
    # @private
    class Writer
      # Wersja Minari, z której formatem zgodne są pliki.
      MINARI_VERSION = '0.6.0'

      # directory: katalog zbioru, name: jego identyfikator, spec: EnvSpec albo nil.
      # metadata: dodatkowe opisy, np. algorithm_name, author, description.
      def initialize(directory, name:, observation_space:, action_space:, spec: nil, metadata: {})
        @directory = directory
        @metadata = {
          total_episodes: 0, total_steps: 0, data_format: 'hdf5', jpeg_encoding: false,
          observation_space: SpaceFormat.dump(observation_space), action_space: SpaceFormat.dump(action_space),
          **(spec ? { env_spec: SpaceFormat.dump_spec(spec) } : {}),
          dataset_id: name, minari_version: MINARI_VERSION, **metadata
        }
        # Minari trzyma autorów jako listy.
        %i[author author_email].each { |key| @metadata[key] = Array(@metadata[key]) if @metadata.key?(key) }
      end

      # Zapisuje epizody i zwraca Dataset. Katalog zbioru powstaje dopiero po udanym zapisie całości.
      def write(episodes)
        raise Error, "#{@directory} already exists" if File.exist?(@directory)

        temporary = "#{@directory}.#{SecureRandom.hex(4)}.tmp"
        write_files(File.join(temporary, 'data'), episodes)
        File.rename(temporary, @directory)
        Dataset.new(@directory)
      ensure
        FileUtils.rm_rf(temporary) if temporary
      end

      private

      def write_files(data, episodes)
        FileUtils.mkdir_p(data)
        file = File.join(data, Dataset::EPISODES)
        HDF5.open(file, :write) { |root| episodes.each_with_index { |episode, index| add(root, episode, index) } }
        @metadata[:dataset_size] = (File.size(file) / 1e6).round(1)
        File.write(File.join(data, Dataset::METADATA), JSON.generate(@metadata))
      end

      def add(root, episode, index)
        root.group("episode_#{index}", create: true) do |group|
          attributes(episode, index).each { |key, value| group.write_attribute(key, value) }
          %i[observations actions rewards terminations truncations infos].each do |name|
            value = episode[name]
            group.write(name.to_s, value) unless value.nil?
          end
        end
        @metadata[:total_episodes] += 1
        @metadata[:total_steps] += episode.total_steps
      end

      def attributes(episode, index)
        rewards = Tensors.floats(episode.rewards)
        mean = rewards.sum / rewards.size
        deviation = Math.sqrt(rewards.sum { |value| (value - mean)**2 } / rewards.size)
        result = { 'id' => index, 'total_steps' => rewards.size, 'rewards_sum' => rewards.sum,
                   'rewards_mean' => mean, 'rewards_std' => deviation, 'rewards_max' => rewards.max,
                   'rewards_min' => rewards.min }
        result['seed'] = episode.seed if episode.seed
        result.merge(flatten('options', episode.options || {}))
      end

      def flatten(prefix, options)
        options.each_with_object({}) do |(key, value), result|
          name = "#{prefix}/#{key}"
          value.is_a?(Hash) ? result.merge!(flatten(name, value)) : result[name] = value
        end
      end
    end
  end
end
