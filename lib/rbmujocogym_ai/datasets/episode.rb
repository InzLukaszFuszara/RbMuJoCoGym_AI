# frozen_string_literal: true

module RbMuJoCoGymAI
  module Datasets
    # Zapisany epizod o długości T:
    #
    # * observations: tensor [T + 1, ...] albo Hash takich tensorów, razem z obserwacją początkową i końcową,
    # * actions: tensor [T, rozmiar akcji], rewards: tensor [T],
    # * terminations i truncations: tensory bool [T],
    # * infos: Hash tensorów, zwykle [T + 1, ...], albo nil,
    # * seed i options: argumenty reset, od którego zaczął się epizod, albo nil.
    Episode = Struct.new(:id, :seed, :options, :observations, :actions, :rewards, :terminations, :truncations, :infos,
                         keyword_init: true) do
      # Liczba kroków. Obserwacji jest o jedną więcej.
      def total_steps = rewards.sizes.first
      alias_method :size, :total_steps

      # Suma nagród.
      def return = rewards.to(:float64).sum.item

      # Czy epizod skończył się stanem końcowym, a nie limitem czasu.
      def terminated? = total_steps.positive? && terminations[-1].item

      # Krótki opis z liczbą kroków i sumą nagród.
      def inspect = "#<#{self.class} #{id}: #{total_steps} steps, return #{self.return.round(3)}>"
    end
  end
end
