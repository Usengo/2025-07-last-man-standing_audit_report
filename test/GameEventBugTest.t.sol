// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Test.sol";
import "../src/Game.sol";

/**
 * @title GameEventBugTest
 * @notice Proof of Concept for incorrect prizeAmount emission in GameEnded event.
 *         Works both before and after the fix by toggling the `expectBug` flag.
 */
contract GameEventBugTest is Test {
    Game game;

    // Copy the event from Game so we can use `expectEmit`
    event GameEnded(
        address indexed winner,
        uint256 prizeAmount,
        uint256 timestamp,
        uint256 round
    );

    // Toggle this to `true` if testing buggy version, `false` for fixed version
    bool expectBug = false;

    function setUp() public {
        // Deploy Game with parameters: claimFee=1 ETH, gracePeriod=60s, feeIncrease=10%, platformFee=5%
        game = new Game(1 ether, 60, 10, 5);
    }

    function test_DeclareWinner_PrizeAmountEmission() public {
        vm.deal(address(1), 5 ether);

        // Step 1: Player1 claims the throne
        vm.startPrank(address(1));
        game.claimThrone{value: game.claimFee()}();
        vm.stopPrank();

        // Step 2: Simulate grace period expiry
        vm.warp(block.timestamp + game.gracePeriod() + 1);

        // Step 3: Expect correct or buggy prize emission
        vm.expectEmit(true, true, false, true);

        if (expectBug) {
            // Buggy behavior: pot is reset before emit, so prize = 0
            emit GameEnded(address(1), 0, block.timestamp, 1);
        } else {
            // Fixed behavior: emit actual pot amount
            uint256 prize = game.pot();
            emit GameEnded(address(1), prize, block.timestamp, 1);
        }

        // Trigger the emission
        game.declareWinner();
    }
}
