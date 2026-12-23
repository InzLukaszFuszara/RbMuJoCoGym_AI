# frozen_string_literal: true

module RbMuJoCoGymAI
  module Datasets
    # Zbiór epizodów w formacie Minari. Epizody są wczytywane z pliku dopiero, gdy są potrzebne.
    class Dataset
      include Enumerable

      # Nazwa pliku z opisem zbioru.
      METADATA = 'metadata.json'

      # Nazwa pliku z epizodami.
      EPISODES = 'main_data.hdf5'

      attr_reader :directory, :metadata

      # directory: katalog zbioru, w którym jest podkatalog data.
      def initialize(directory)
        @directory = directory
        @metadata = JSON.parse(File.read(File.join(directory, 'data', METADATA)), allow_nan: true)
        format = metadata.fetch('data_format', 'hdf5')
        raise FormatError, "Unsupported data format #{format}, expected hdf5" unless format == 'hdf5'
      end

      # Identyfikator zbioru, np. `D4RL/pen/human-v2`.
      def id = metadata['dataset_id']

      # Liczba epizodów.
      def size = metadata.fetch('total_episodes')

      # Liczba kroków we wszystkich epizodach.
      def total_steps = metadata.fetch('total_steps')

      # Przestrzeń obserwacji zapisana w zbiorze.
      def observation_space = @observation_space ||= read_space('observation_space')

      # Przestrzeń akcji zapisana w zbiorze.
      def action_space = @action_space ||= read_space('action_space')

      # Opis środowiska, z którego pochodzą dane: EnvSpec albo nil.
      def env_spec = metadata['env_spec'] && SpaceFormat.load_spec(metadata['env_spec'])

      # Tworzy środowisko, z którego pochodzą dane. id zastępuje identyfikator, np. gdy zbiór powstał w starszej
      # wersji środowiska, a pozostałe opcje trafiają do RbMuJoCoGymAI.make.
      def make_env(id: nil, **options)
        spec = env_spec || raise(Error, 'The dataset does not describe its environment')
        RbMuJoCoGymAI.make(id || spec.id, max_episode_steps: spec.max_episode_steps || false, **spec.kwargs, **options)
      end

      def [](index)
        position = index.negative? ? index + size : index
        raise IndexError, "Episode #{index} is out of range, the dataset has #{size}" unless position.between?(0,
                                                                                                               size - 1)

        open { |file| read(file, position) }
      end

      # Kolejne epizody; plik jest otwarty przez cały czas.
      def each
        return enum_for { size } unless block_given?

        open { |file| size.times { |index| yield read(file, index) } }
        self
      end

      # Krótki opis z liczbą epizodów i kroków.
      def inspect = "#<#{self.class} #{id || directory}: #{size} episodes, #{total_steps} steps>"

      private

      def open(&) = HDF5.open(File.join(directory, 'data', EPISODES), &)

      # Starsze zbiory nie zapisują przestrzeni, wtedy pochodzą ze środowiska.
      def read_space(name)
        return SpaceFormat.load(metadata[name]) if metadata[name]

        env = make_env
        env.public_send(name)
      ensure
        env&.close
      end

      def read(file, index)
        file.group("episode_#{index}") do |group|
          attributes = nest(group.attributes)
          Episode.new(id: index, seed: attributes[:seed], options: attributes[:options],
                      observations: read_observations(group), actions: group.read('actions'),
                      rewards: group.read('rewards'), terminations: group.read('terminations'),
                      truncations: group.read('truncations'),
                      infos: (group.read('infos').transform_keys(&:to_sym) if group.key?('infos')))
        end
      end

      # Obrazy uint8 Minari zapisuje jako JPEG.
      def read_observations(group)
        value = group.read('observations')
        spaces = observation_space.is_a?(Spaces::Dict) ? observation_space.spaces.values : [observation_space]
        if metadata.fetch('jpeg_encoding', true) && spaces.any? { |space| image?(space) }
          raise FormatError, 'Datasets with JPEG images are not supported'
        end

        value.is_a?(Hash) ? value.transform_keys(&:to_sym) : value
      end

      def image?(space) = space.is_a?(Spaces::Box) && space.dtype == :uint8 && space.shape.size == 3

      # Klucze 'options/goal_cell' zamienia na zagnieżdżone Hash z symbolami.
      def nest(attributes)
        attributes.each_with_object({}) do |(key, value), result|
          *path, name = key.split('/').map(&:to_sym)
          path.inject(result) { |node, part| node[part] ||= {} }[name] = value
        end
      end
    end
  end
end
