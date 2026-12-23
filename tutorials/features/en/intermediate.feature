Feature: Intermediate tutorials
  The reader copies code from the site, runs it with the installed gem and gets the same results.

  Scenario Outline: <tutorial>
    Given I open the tutorial site in English
    When I choose the tutorial "<tutorial>" from the list
    And I add the code of each step to a file and run it, getting the output shown on the page every time
    And I add the solution of the exercise
    Then the program finally prints "<result>"

    Examples:
      | tutorial                    | result                     |
      | Your own environment        | The observation from reset |
      | An environment with a goal  | [0.0, -1.0]                |
      | Many copies at once         | 400 420                    |
      | Wrappers                    | true                       |
      | Pick and place              | true                       |
      | Find the way through a maze | 16                         |
      | Change the laws of physics  | true                       |
      | Record a dataset            | true                       |
      | Several agents in one robot | 3 [8]                      |
      | Learning without gradients  | 38400                      |
