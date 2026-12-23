# frozen_string_literal: true

module RbMuJoCoGymAI
  # Klasa bazowa błędów gema.
  class Error < StandardError; end

  # Nieznany identyfikator środowiska.
  class UnknownEnvironmentError < Error; end

  # Wywołano step przed reset albo po zakończeniu epizodu.
  class ResetNeededError < Error; end

  # check_env znalazło w środowisku niezgodność z interfejsem Env.
  class InvalidEnvironmentError < Error; end

  # MuJoCo nie wczytało modelu.
  class ModelError < Error; end

  # Nie można narysować obrazu, np. brakuje biblioteki OpenGL lub ekranu.
  class RenderingError < Error; end
end
