# frozen_string_literal: true

require 'json'
require 'fileutils'
require 'securerandom'

require 'rbmujocogym_ai'

require_relative 'datasets/hdf5_library'
require_relative 'datasets/hdf5_values'
require_relative 'datasets/hdf5_types'
require_relative 'datasets/hdf5'
require_relative 'datasets/space_format'
require_relative 'datasets/episode'
require_relative 'datasets/dataset'
require_relative 'datasets/writer'
require_relative 'datasets/recorder'
require_relative 'datasets/replay'

module RbMuJoCoGymAI
  # Zapis przebiegów i zbiory danych w formacie Minari (HDF5). Wczytuje je osobne: require 'rbmujocogym_ai/datasets'.
  # Potrzebna jest biblioteka systemowa libhdf5, ale nie Python.
  #
  #   dataset = RbMuJoCoGymAI::Datasets.open('D4RL/door/human-v2')
  #   dataset[0].rewards                      # tensor z nagrodami pierwszego epizodu
  #   RbMuJoCoGymAI::Datasets.replay(dataset[0], dataset.make_env)
  module Datasets
    # Zbiór w formacie, którego gem nie obsługuje.
    class FormatError < Error; end

    module_function

    # Katalog zbiorów, taki sam jak w Minari.
    def root = ENV.fetch('MINARI_DATASETS_PATH') { File.join(Dir.home, '.minari', 'datasets') }

    # Otwiera zbiór o podanym identyfikatorze Minari albo z podanego katalogu.
    def open(name) = Dataset.new(path(name))

    # Identyfikatory zbiorów z katalogu root.
    def ids
      Dir[File.join(root, '**', 'data', 'metadata.json')]
        .map { |file| File.dirname(file, 2).delete_prefix("#{root.chomp('/')}/") }.sort
    end

    # Katalog zbioru: istniejąca ścieżka albo identyfikator w katalogu root.
    def path(name)
      candidates = [name.to_s, File.join(root, name.to_s)]
      candidates.find { |directory| File.exist?(File.join(directory, 'data', 'metadata.json')) } ||
        raise(Error, "No Minari dataset in #{candidates.join(' or ')}. " \
                     "Datasets can be downloaded with: minari download #{name}")
    end

    # Zapisuje epizody, np. z kilku obiektów Recorder, jako nowy zbiór i zwraca Dataset.
    #
    # name: identyfikator zbioru, np. 'door/moje-v0', env: środowisko, z którego pochodzą epizody, directory: katalog
    # zamiast root. Pozostałe opcje trafiają do opisu zbioru, np. algorithm_name, author, description.
    def save(name, episodes, env:, directory: nil, **metadata)
      raise Error, 'No recorded episodes' if episodes.empty?

      Writer.new(directory || prepare(name), name: name, observation_space: env.observation_space,
                                             action_space: env.action_space, spec: env.unwrapped.spec,
                                             metadata: metadata).write(episodes)
    end

    # Minari wymaga pliku namespace_metadata.json w katalogu przestrzeni nazw.
    def prepare(name)
      directory = File.join(root, name)
      FileUtils.mkdir_p(File.dirname(directory))
      namespace = File.join(File.dirname(directory), 'namespace_metadata.json')
      File.write(namespace, '{}') if name.include?('/') && !File.exist?(namespace)
      directory
    end
    private_class_method :prepare

    # Powtarza epizod w środowisku i porównuje przebieg z zapisem. Opisuje to klasa Replay.
    def replay(episode, env, **options, &) = Replay.new(episode, env, **options).run(&)
  end
end
