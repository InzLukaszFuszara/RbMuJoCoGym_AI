# frozen_string_literal: true

module RbMuJoCoGymAI
  module Datasets
    # Nakładka, która zapamiętuje przebiegi, a potem zapisuje je jako zbiór Minari:
    #
    #   env = RbMuJoCoGymAI::Datasets::Recorder.new(RbMuJoCoGymAI.make('AdroitHandDoor-v2'))
    #   # ... reset i step jak zwykle
    #   dataset = env.save('door/moje-v0', algorithm_name: 'polityka z PPO')
    #
    # Reset bez ziarna dostaje losowe, żeby każdy epizod dało się powtórzyć.
    class Recorder < Wrappers::Wrapper
      # Zakończone epizody.
      attr_reader :episodes

      # infos: zapisuje też info. Pomija wpisy, które nie są liczbami, i te, których nie ma w każdym kroku.
      def initialize(env, infos: true)
        super(env)
        @record_infos = infos
        @episodes = []
      end

      def reset(seed: nil, options: nil)
        finish(truncated: true)
        seed ||= SecureRandom.random_number(2**63)
        observation, info = env.reset(seed: seed, options: options)
        @current = { seed: seed, options: options, observations: [observation], actions: [], rewards: [],
                     terminations: [], truncations: [], infos: [info] }
        [observation, info]
      end

      def step(action)
        raise ResetNeededError, 'Call reset before the first step' unless @current

        env.step(action).tap { |result| record([action, *result]) }
      end

      # Zapisuje zebrane epizody. name: identyfikator zbioru, np. 'door/moje-v0', directory: katalog zamiast
      # Datasets.root. Pozostałe opcje trafiają do opisu zbioru, np. algorithm_name, author, description.
      # Epizod w trakcie zostaje przerwany (truncated).
      def save(name, directory: nil, **metadata)
        finish(truncated: true)
        raise Error, 'No recorded episodes' if episodes.empty?

        writer = Writer.new(directory || prepare(name), name: name, observation_space: observation_space,
                                                        action_space: action_space, spec: unwrapped.spec,
                                                        metadata: metadata)
        writer.write(episodes).tap { @episodes = [] }
      end

      private

      # Minari wymaga pliku namespace_metadata.json w katalogu przestrzeni nazw.
      def prepare(name)
        directory = File.join(Datasets.root, name)
        FileUtils.mkdir_p(File.dirname(directory))
        namespace = File.join(File.dirname(directory), 'namespace_metadata.json')
        File.write(namespace, '{}') if name.include?('/') && !File.exist?(namespace)
        directory
      end

      COLUMNS = %i[actions observations rewards terminations truncations infos].freeze
      private_constant :COLUMNS

      def record(step)
        COLUMNS.zip(step) { |key, value| @current[key] << value }
        finish if @current[:terminations].last || @current[:truncations].last
      end

      def finish(truncated: false)
        current = @current
        @current = nil
        return if current.nil? || current[:rewards].empty?

        current[:truncations][-1] = true if truncated && !current[:terminations].last
        actions = Tensors.matrix(current[:actions].map { |action| Tensors.floats(action) })
        @episodes << Episode.new(
          **current, id: episodes.size, observations: Tensors.stack(current[:observations]),
                     actions: actions.to(action_space.dtype), rewards: Tensors.vector(current[:rewards].map(&:to_f)),
                     terminations: Tensors.flags(current[:terminations]),
                     truncations: Tensors.flags(current[:truncations]),
                     infos: (stack_infos(current[:infos]) if @record_infos)
        )
      end

      # Zapis Minari ma też info z reset. Wpis, którego reset nie zwraca, ma tam NaN albo false.
      def stack_infos(infos)
        keys = infos.drop(1).map(&:keys).reduce(:&)
        keys.to_h { |key| [key, column(infos.map { |info| info[key] })] }.compact
      end

      def column(values)
        first, *rest = values
        if rest.all?(Numeric) then Tensors.vector([first || Float::NAN, *rest].map(&:to_f))
        elsif rest.all? { |value| [true, false].include?(value) } then Tensors.flags(values)
        elsif rows?(values) then Tensors.matrix(values.map { |row| row.map(&:to_f) })
        end
      end

      # Niepuste tablice liczb tej samej długości.
      def rows?(values)
        values.all? { |row| row.is_a?(Array) && row.any? && row.size == values.first.size && row.all?(Numeric) }
      end
    end
  end
end
