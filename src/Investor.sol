pragma solidity ^0.8.0;

import "@openzeppelin/contracts/access/AccessControl.sol";
import "@openzeppelin/contracts/token/ERC20/ERC20.sol";

contract Investor is AccessControl {
    //*********************************************************************//
    // ---------------------------- structs ------------------------------ //
    //*********************************************************************//

    struct FairLaunchProperties {
        bool enabled;
        DateProperties dateProperties;
        TaxProperties taxProperties;
    }

    struct DateProperties {
        uint256 startDate;
        uint256 endDate;
    }

    struct TaxProperties {
        uint256 sellTax;
        bool sellTaxEnabled;
        address taxAddress;
    }

    //*********************************************************************//
    // ---------------------------- errors ------------------------------- //
    //*********************************************************************//

    error BlacklistedAddress(address);

    error ZeroAddressError();
    error saleTokenBalanceZeroError();
    error EthBalanceZeroError();
    error TransferEthFailed();
    error TransfersaleTokenFailed();
    error InnsufficientsaleTokenBalanceError();

    error InsufficientAllowanceError();
    error PriceZeroError();
    error TotalSupplyZeroError();

    error FairLaunchNotStartedError();
    error InsufficientETHBalanceError();
    error FairLaunchNotEnabledError();

    error SellTaxMustBeGreaterThanZeroError();
    error InvalidAmountError();
    error FairLaunchAlreadyEndedError();
    error AmountMustBeGreaterThanPriceError();

    //*********************************************************************//
    // ---------------------------- modifiers ---------------------------- //
    //*********************************************************************//

    /**
     * @dev Modifier to check if address is not zero
     * @param _address Address to check
     */
    modifier notZeroAddress(address _address) {
        _notZeroAddress(_address);
        _;
    }

    /**
     * @dev Modifier to check if address is blacklisted
     * @param _address Address to check
     */

    modifier onlyNotBlacklisted(address _address) {
        if (hasRole("BLACKLISTED_ROLE", _address))
            revert BlacklistedAddress(_address);
        _;
    }

    //*********************************************************************//
    // ---------------------------- public variables --------------------- //
    //*********************************************************************//

    FairLaunchProperties public fairLaunchProperties;

    //@dev saleToken is a pre-deployed fully-standard ERC20
    ERC20 public saleToken;

    //*********************************************************************//
    // ---------------------------- constructor -------------------------- //
    //*********************************************************************//

    constructor(
        FairLaunchProperties memory _fairLaunchProperties,
        ERC20 _token
    ) {
        fairLaunchProperties = _fairLaunchProperties;
        saleToken = _token;
    }

    //*********************************************************************//
    // --------------------- external functions -------------------------- //
    //*********************************************************************//

    /**
     * @dev Buy tokens using ETH
     */
    function buy()
        public
        payable
        onlyNotBlacklisted(msg.sender)
        returns (uint saleTokenAmount)
    {
        if (!fairLaunchProperties.enabled) revert FairLaunchNotEnabledError();
        if (block.timestamp < fairLaunchProperties.dateProperties.startDate)
            revert FairLaunchNotStartedError();
        if (block.timestamp >= fairLaunchProperties.dateProperties.endDate)
            revert FairLaunchAlreadyEndedError();

        uint256 ethAmount = msg.value;

        if (address(msg.sender).balance < ethAmount)
            revert InsufficientETHBalanceError();

        uint256 price = getPrice();
        
        if (ethAmount == 0) revert InvalidAmountError();
        if (ethAmount < price) revert AmountMustBeGreaterThanPriceError();

        saleTokenAmount = (ethAmount * (10 ** saleToken.decimals())) / price;

        bool success = saleToken.transfer(msg.sender, saleTokenAmount);
        if (!success) revert TransfersaleTokenFailed();

        return saleTokenAmount;
    }

    /**
     * @dev Sell meme tokens for ETH
     * @param saleTokenAmount The amount of meme tokens to sell
     */

    function sell(uint256 saleTokenAmount) external {
        if (!fairLaunchProperties.enabled) revert FairLaunchNotEnabledError();
        if (block.timestamp < fairLaunchProperties.dateProperties.startDate)
            revert FairLaunchNotStartedError();
        if (block.timestamp >= fairLaunchProperties.dateProperties.endDate)
            revert FairLaunchAlreadyEndedError();

        if (saleTokenAmount == 0) revert InvalidAmountError();
        if (saleToken.balanceOf(address(msg.sender)) < saleTokenAmount)
            revert InnsufficientsaleTokenBalanceError();

        uint256 price = getPrice();
        uint256 ethAmount = (saleTokenAmount * price) /
            (10 ** saleToken.decimals());

        uint256 taxAmount;

        if (fairLaunchProperties.taxProperties.sellTaxEnabled) {
            if (fairLaunchProperties.taxProperties.sellTax == 0)
                revert SellTaxMustBeGreaterThanZeroError();

            taxAmount =
                (ethAmount * fairLaunchProperties.taxProperties.sellTax) /
                10000;
            ethAmount -= taxAmount;
        }

        if (address(this).balance < ethAmount)
            revert InsufficientETHBalanceError();

        bool success = saleToken.transferFrom(
            msg.sender,
            address(this),
            saleTokenAmount
        );
        if (!success) revert TransfersaleTokenFailed();

        if (fairLaunchProperties.taxProperties.sellTaxEnabled) {
            if (address(this).balance < taxAmount)
                revert InsufficientETHBalanceError();

            (bool successTax, ) = payable(
                fairLaunchProperties.taxProperties.taxAddress
            ).call{value: taxAmount}("");
            if (!successTax) revert TransferEthFailed();
        }

        (bool successEth, ) = payable(msg.sender).call{value: ethAmount}("");
        if (!successEth) revert TransferEthFailed();
    }

    /**
     * @dev This function updates the fair launch properties
     * @param _fairLaunchProperties - new fair launch properties
     * @return true if the function is executed successfully
     */
    function updateFairLaunchProperties(
        FairLaunchProperties memory _fairLaunchProperties
    ) external returns (bool) {
        fairLaunchProperties = _fairLaunchProperties;

        return true;
    }

    //*********************************************************************//
    // --------------------- public functions -----------------------------//
    //*********************************************************************//

    function _notZeroAddress(address _address) internal pure {
        if (_address == address(0)) revert ZeroAddressError();
    }

    //*********************************************************************//
    // --------------------- view functions ------------------------------ //
    //*********************************************************************//

    function getPrice() public view returns (uint256) {
        uint256 saleTokenBalance = saleToken.balanceOf(address(this));
        uint256 ethBalance = address(this).balance;

        if (saleTokenBalance == 0) revert saleTokenBalanceZeroError();
        if (ethBalance == 0) revert EthBalanceZeroError();

        uint256 price = (ethBalance * (10 ** saleToken.decimals())) /
            saleTokenBalance;
        return price;
    }

    /**
     * @dev Returns the sale token balance of the contract
     * @return balance of sale token
     */
    function getMemeTokenBalanceTotal() public view returns (uint256) {
        return saleToken.
        balanceOf(address(this));
    }
}