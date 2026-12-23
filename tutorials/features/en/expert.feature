Feature: Expert tutorials
  The reader copies code from the site, runs it with the installed gem and gets the same results.

  Scenario Outline: <tutorial>
    Given I open the tutorial site in English
    When I choose the tutorial "<tutorial>" from the list
    And I add the code of each step to a file and run it, getting the output shown on the page every time
    And I add the solution of the exercise
    Then the program finally prints "<result>"

    Examples:
      | tutorial                        | result |
      | SAC with HER                    | true   |
      | PPO on your own environment     | true   |
      | A robot that sees               | true   |
      | Planning in simulation          | 192000 |
      | The simulation as a ROS 2 robot | true   |
