// // SPDX-License-Identifier: MIT
// pragma solidity ^0.8.20;

// import "src/Game.sol";
// import "@openzeppelin/contracts/access/Ownable.sol";

// contract GameEchidnaTest is Game {
//     address public initialOwner;
//     bool public resetCalled;

//     constructor() {
//         // Record initial owner
//         initialOwner = owner();
//         resetCalled = false;

//         // Ensure safe starting state
//         // If the Game contract starts active by default, reset it
//         try this.reset() {
//             // reset worked
//         } catch {
//             // ignore if it reverts
//         }
//     }

//     // --- Actions Echidna can try ---

//     function startGameAction() public payable {
//         // Call the actual startGame() from Game.sol
//         try this.startGame() {
//         } catch {
//             // ignore revert
//         }
//     }

//     function resetAction() public {
//         resetCalled = true;
//         try this.reset() {
//         } catch {
//             // ignore revert
//         }
//     }

//     function changeOwnerAction(address newOwner) public {
//         try this.transferOwnership(newOwner) {
//         } catch {
//             // ignore revert
//         }
//     }

//     // --- Invariants ---
//     function echidna_owner_constant() public view returns (bool) {
//         // Owner should remain the same
//         return owner() == initialOwner;
//     }

//     function echidna_no_reset_when_active() public view returns (bool) {
//         // Use the public getter to check if active
//         if (isGameActive() && resetCalled) {
//             return false;
//         }
//         return true;
//     }

//     // --- Helper ---
//     function isGameActive() internal view returns (bool) {
//         // If Game.sol doesn't have a public gameActive var, 
//         // replace this with a public function or logic that detects active state.
//         try this.getGameActive() returns (bool active) {
//             return active;
//         } catch {
//             return false; // fallback
//         }
//     }
// }
