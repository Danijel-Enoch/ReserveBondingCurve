pragma solidity 0.8.20;
import "./Token.sol";   

contract CollateralPool is Ownable {   



struct Collateral {
        uint256 virtualSupply;
        uint256 virtualBalance;
        uint256 realBalance;
        uint32  reserveRatio;
        address creator;
}

  uint256 createTokenfee=0.01 ether;


  uint256 constant ONE_HUDNRED_PERCENT = 10000;

  uint256 public constant PCT_BASE = 10 ** 18; // 0% = 0; 1% = 10 ** 16; 100% = 10 ** 18
    uint32  public constant PPM      = 1000000;
     uint256 public buyFeePct = 10000;
       uint256 public sellFeePct = 20000;
 // uint constant ONE_HUDNRED_PERCENT = 10000;
  // counter unique id for both token and pool
  uint256 public tokenId = 0;

  address feesWallet;


  //map id to collateral
  mapping (address => Collateral) public _collaterals;  

  mapping (address => uint256) public tokenPrices;



//errors
 string private constant ERROR_SLIPPAGE_EXCEEDS_LIMIT         = "MM_SLIPPAGE_EXCEEDS_LIMIT";
  string private constant ERROR_TRANSFER_FAILED                = "MM_TRANSFER_FAILED";


  constructor()Ownable(){
    feesWallet=msg.sender;

  }
    function getSellAmount(uint _amount, uint _paymentTokenReserve, uint _debtTokenTotalSupply, uint _reserveRate) internal pure returns(uint out){
        out = _getAmountOut(
            _amount, 
            _debtTokenTotalSupply,                      // debt token supply is reserve in, 
            _paymentTokenReserve,                       // payment token is reserve out
            _reserveRate,
            false
        );
    }

    function getPurchaseAmount(uint _amount, uint _paymentTokenReserve, uint _debtTokenTotalSupply, uint _reserveRate) internal   pure returns(uint out){
        out = _getAmountOut(
            _amount,
            _paymentTokenReserve,                        // payment token is reserve in
            _debtTokenTotalSupply,                       // debt token is reserve out
            _reserveRate,
            true
        );
    }


     function _getAmountOut(uint amountIn, uint reserveIn, uint reserveOut, uint _reserveRatio, bool purchaseIn) internal pure returns(uint){
        uint amountInWithFee = amountIn;
        uint numerator = amountInWithFee * reserveOut;
        uint denominator = ((reserveIn) + ((ONE_HUDNRED_PERCENT - _reserveRatio) * amountInWithFee)/ ONE_HUDNRED_PERCENT);
        return purchaseIn ? 
        (numerator * _reserveRatio) / ((denominator) * ONE_HUDNRED_PERCENT) : 
        (numerator * ONE_HUDNRED_PERCENT) / ((denominator) * _reserveRatio); 
    }

    // create token
    function createToken ( string memory name, string memory  symbol, uint256 buyAmount) public payable{
        require(msg.value >= createTokenfee, "Not enough Ether to create token");
        if(buyAmount>0){
            require(msg.value >= buyAmount + createTokenfee, "Not enough eth to buy and create at the saame time ");
        }

        MemeFunToken newMemeFunToken = new MemeFunToken(address(this), name, symbol);
        //create pool
        createPool(address(newMemeFunToken), msg.sender);
        // if buy amount is set then buy also round up poool creation 
        if (buyAmount > 0) {
            buyFromPool(address(newMemeFunToken), buyAmount, 0);
        }

        tokenId++;
    }
    // create pool 
    function createPool(address tokenAddress,address creator) public{
        require(tokenAddress != address(0), "Invalid token address");
        _collaterals[tokenAddress] = Collateral (1_000_000_000 , 1 ether, 0 ,  3000,creator);

    }
    // buy from pool
    function buyFromPool(address tokenAddress,uint256 amountIn,uint256 minAmountOut) public payable{
        require (tokenAddress != address(0), "Invalid token address");
         require(amountIn >= 0, "Not enough Ether to buy");
        require(msg.value >= amountIn, "Not enough Ether to buy");
         require(minAmountOut >= 0, "Not enough Ether to buy");
       
         uint256 fee = amountIn * (buyFeePct) / (PCT_BASE);
        uint256 depositAmountLessFee = amountIn - (fee);

        uint256 collateralSupply = (_collaterals[tokenAddress].virtualSupply);
        uint256 collateralBalanceOfReserve = _collaterals[tokenAddress].virtualBalance +  _collaterals[tokenAddress].realBalance ;
        uint32 reserveRatio = _collaterals[tokenAddress].reserveRatio;

        uint256 returnAmount = getPurchaseAmount(depositAmountLessFee, collateralBalanceOfReserve, collateralSupply, reserveRatio);

        require(returnAmount >= minAmountOut, ERROR_SLIPPAGE_EXCEEDS_LIMIT);

        if(fee>0){
            payable(feesWallet).transfer(fee);
        }

        if(returnAmount > 0){  
             require( ERC20(tokenAddress).transfer(msg.sender, returnAmount), ERROR_TRANSFER_FAILED);
         }

         _collaterals[tokenAddress].realBalance += depositAmountLessFee;


         //emit event 
    }
    // sell to pool
    function sellToPool(address tokenAddress,uint256 amountIn,uint256 minAmountOut) public{
        require (tokenAddress != address(0), "Invalid token address");
         require(amountIn >= 0, "Not enough Ether to sell");
         require(minAmountOut >= 0, "Not enough Ether to sell");
       
         uint256 collateralSupply = (_collaterals[tokenAddress].virtualSupply);
        uint256 collateralBalanceOfReserve = _collaterals[tokenAddress].virtualBalance +  _collaterals[tokenAddress].realBalance ;
        uint32 reserveRatio = _collaterals[tokenAddress].reserveRatio;

        uint256 returnAmount = getSellAmount(amountIn, collateralBalanceOfReserve, collateralSupply, reserveRatio);



         require(returnAmount >= minAmountOut, ERROR_SLIPPAGE_EXCEEDS_LIMIT);
        require(ERC20(tokenAddress).transferFrom(msg.sender, address(this), amountIn), ERROR_TRANSFER_FAILED);

        uint256 fee = (returnAmount * (sellFeePct))/(PCT_BASE);
        uint256 returnAmountLessFee = returnAmount - (fee);

        if (returnAmountLessFee > 0) {
             payable(feesWallet).transfer(returnAmountLessFee);
        }
        if (fee > 0) {
            payable(feesWallet).transfer(fee);
        }
        _collaterals[tokenAddress].realBalance -= returnAmountLessFee;
    }



    //get price 
    function getPrice(address tokenAddress) public  returns ( uint256 ) {

    uint256 collateralSupply = (_collaterals[tokenAddress].virtualSupply);

    uint256 collateralBalanceOfReserve = _collaterals[tokenAddress].virtualBalance +  _collaterals[tokenAddress].realBalance ;

        uint32 reserveRatio = _collaterals[tokenAddress].reserveRatio;

        uint256 returnAmount = getSellAmount(1 ether, collateralBalanceOfReserve, collateralSupply, reserveRatio);
          return returnAmount;
    }

    // get sell amount out
       function getSellAmountIn(address tokenAddress,uint256 amount) public  returns ( uint256 ) {
         uint256 collateralSupply = (_collaterals[tokenAddress].virtualSupply);

    uint256 collateralBalanceOfReserve = _collaterals[tokenAddress].virtualBalance +  _collaterals[tokenAddress].realBalance ;

        uint32 reserveRatio = _collaterals[tokenAddress].reserveRatio;

        uint256 returnAmount = getSellAmount(amount, collateralBalanceOfReserve, collateralSupply, reserveRatio);

          return returnAmount;

       }
    // get buy amount out 
    function getpurchaseAmountIn(address tokenAddress,uint256 amount) public  returns ( uint256 ) {

        uint256 collateralSupply = (_collaterals[tokenAddress].virtualSupply);

        uint256 collateralBalanceOfReserve = _collaterals[tokenAddress].virtualBalance +  _collaterals[tokenAddress].realBalance ;

        uint32 reserveRatio = _collaterals[tokenAddress].reserveRatio;

        uint256 returnAmount = getPurchaseAmount(amount, collateralBalanceOfReserve, collateralSupply, reserveRatio);

        return returnAmount;

    }
    //set  fees
    // delete pool
    // withdraw and add liquidity 
    function getpurchaseAmountOut(address tokenAddress,uint256 amount) public  onlyOwner {
        // withdraw and add liquidity 
    }






  
}   