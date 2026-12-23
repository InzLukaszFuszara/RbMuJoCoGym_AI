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

    # Powtarza epizod w środowisku i porównuje przebieg z zapisem. Opisuje to klasa Replay.
    def replay(episode, env, **options, &) = Replay.new(episode, env, **options).run(&)
  end
end
