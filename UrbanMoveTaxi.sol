// SPDX-License-Identifier: MIT

pragma solidity ^0.8.20;

/*
 * UrbanMove Taxi Contract (escrow)
 * The passenger books and pays 2 Ether into the contract. The contract holds
 * the money and releases it to the driver only when the passenger confirms
 * arrival. Before that, the booking can be cancelled and the passenger refunded.
 */

contract UrbanMoveTaxi {

    // Fixed addresses (Remix sample accounts). Replace them with two addresses
    // from YOUR Ganache workspace: they are different on every machine.
    address public constant PASSENGER = 0x5B38Da6a701c568545dCfcB03FcB875f56beddC4; // books and pays
    address public constant DRIVER = 0xAb8483F64d9C6d1EcF9b849Ae677dD3315835cb2;    // receives the fare

    uint256 public constant FARE = 2 ether; // 1 Ether = 10^18 wei

    // --- Ride progress tracker using Enum ---
    // 0 = NotBooked, 1 = Booked (fare locked), 2 = Completed (driver paid), 3 = Cancelled (refunded)
    enum Phase { NotBooked, Booked, Completed, Cancelled }

    Phase public phase; // public = anyone can read the current status

    // --- Events (permanent log of each step on the blockchain) ---
    event RideBooked(address indexed passenger, address indexed driver, uint256 amount);
    event RideCompleted(address indexed passenger, address indexed driver, uint256 amount);
    event RideCancelled(address indexed cancelledBy, address indexed refundedTo, uint256 amount);

    // --- Access control: if require fails, the transaction reverts with the message ---
    modifier onlyPassenger() {
        require(msg.sender == PASSENGER, "Only the passenger can call this");
        _; // Continue execution
    }

    modifier onlyParticipant() {
        require(msg.sender == PASSENGER || msg.sender == DRIVER, "Only the passenger or driver can call this");
        _;
    }

    // --- Function 1: the passenger books and pays. The Ether stays in the contract ---
    function bookRide() external payable onlyPassenger {
        require(phase == Phase.NotBooked, "Ride already booked");
        require(msg.value == FARE, "Send exactly 2 Ether");

        phase = Phase.Booked;
        emit RideBooked(PASSENGER, DRIVER, msg.value);
    }

    // --- Function 2: the passenger confirms arrival and the contract pays the driver ---
    function confirmArrival() external onlyPassenger {
        require(phase == Phase.Booked, "Ride not booked");

        phase = Phase.Completed; // change state BEFORE sending money (reentrancy protection)

        (bool ok, ) = payable(DRIVER).call{value: FARE}("");
        require(ok, "Transfer failed"); // safety check

        emit RideCompleted(PASSENGER, DRIVER, FARE);
    }

    // --- Function 3: passenger or driver cancels. The refund always goes to the passenger ---
    function cancelBooking() external onlyParticipant {
        require(phase == Phase.Booked, "Ride not booked");

        phase = Phase.Cancelled;

        (bool ok, ) = payable(PASSENGER).call{value: FARE}("");
        require(ok, "Transfer failed");

        emit RideCancelled(msg.sender, PASSENGER, FARE);
    }

    // --- Helper: Ether currently held inside the contract (view = read only, no gas) ---
    function contractBalance() external view returns (uint256) {
        return address(this).balance;
    }

    // Known limitation: if nobody calls confirmArrival() or cancelBooking(),
    // the fare stays locked. A timeout (see lockedUntil in Tutorial 9) could fix it.
}