// SPDX-License-Identifier: MIT
import "@openzeppelin/contracts/security/Pausable.sol";
import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/utils/math/SafeMath.sol";
pragma solidity ^0.8.20;
//多代币银行

contract TokenBank{

    
    using SafeERC20 for IERC20;//申明使用IERC20货币
    event Deposit(address indexed user,address indexed token,uint256 amount);//用户获取代币事件
    event Withdraw(address indexed user,address indexed token,uint256 amount);//提款事件

    mapping(address => mapping(address => uint256)) public balance ; //用户地址映射 到 代币地址 映射到 余额
    address[] public supportedTokens;
    mapping(address => bool) public isTokenSupport;

    function deposit(address token,uint256 amount)external {
        require(token!=address(0),"Token address cannot be zero");
        require(amount >0,"amount cannot be zero");

        if(!isTokenSupport[token]){//检查是否是新货币
            supportedTokens.push(token);//将新货币添加到支持货币中
            isTokenSupport[token] = true;//将新货币存入之后修改是否支持这个货币的值
        }

        IERC20 tokenContract = IERC20(token);//获取代币接口
        uint256 allowance = tokenContract.allowance(msg.sender,address(this));//获取代币的额度

        require(allowance >= amount,"insufficient allowance");//判断代币额度是否大于所存入的货币

        tokenContract.safeTransferFrom(msg.sender,address(this).amount);//将货币转入合约中
        balance[msg.sender][token] +=amount;//合约余额加上所存入的货币数量
        emit Deposit(msg.sender, token, amount);
    }

    function withdraw(address token,uint256 amount)external payable{
        require(token!=address(0),"Token address cannot be zero");//判断代币地址是否为空
        require(amount > 0 ,"amount must be greater than zero");//判断取款金额是否大于0

        uint256 userBalance = balance[msg.sender][token];//将账户余额复制给uint256类型
        require(userBalance >=amount ,"userBalance must be greater than amount");//判断账户余额是否支持取款

        IERC20 tokenContract = IERC20(token);//获取代币接口
        uint256 allowance = tokenContract.allowance(msg.sender,address(this));//获取代币的额度
        require(allowance >= amount,"Insufficient allowance");//判断取款金额是否大于代币额度


        balance[msg.sender][token] -= amount;//为了合约安全必须先减去合约中的货币，再进行合约转账（如果是向合约转账，必须先将货币转入到合约 ）
        tokenContract.safeTransferFrom(msg.sender,address(this).amount);

        emit Withdraw(msg.sender, token, amount);
    }
    //获取用户指定代币的余额
    function getBalance(address user,address token)external payable{
        return balance[user][token];
    }
    //获取合约中指定代币的总余额
    function getContractBalance(address token) external view returns(uint256){
        require(token != address(0),"token address cannot be zero");
        return IERC20(token).balanceOf(address(this));
    }
    //获取合约中代币的数量
    function getSupportedTokenCount() external view returns(uint256){
        return supportedTokens.length;
    }
    //获取所有支持的代币地址
    function getAllSupportTokens() external view returns(address[] memory){
        return supportedTokens;
    }
    //检查用户对某个代币的授权额度
    function getAllAllowance(address user,address token,uint256 amount) external veiw returns(uint256){
        return IERC20(token).address(user,this);
    }
}