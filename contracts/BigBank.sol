// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;
import "./EtherBank.sol";

contract Bigbank is EtherBank{
    uint256 constant public  MinETH = 0.001 ether;
    event OwnershipTransferred(address indexed previousAdmin,address indexed newAdmin);

    modifier minDeposte(){
        require(msg.value >= MinETH,"Deposite must be at least 0.001 ether");
        _;
    }

    modifier notZeroAdmin(address _admin){
        require(_admin != address(0),"new Admin Not is Zero");
        _;
    }

    constructor(){

    }

    function deposit() external payable override minDeposte {
        require(msg.value>0,"amount must be greater than 0");
        userDeposits[msg.sender] += msg.value;
        _toupdatedeposite(msg.sender);
        emit Deposited(msg.sender,msg.value);


    }

    receive()external payable override{
        require(msg.value >= MinETH,"amount cannot be greater than 0.001 ether");
        require(msg.value > 0,"amount must be greater than 0");
    }
    //管理员权限转移函数
    function transferOwnership(address newAdmin) external  Onlyadmin notZeroAdmin(newAdmin){   
        require(newAdmin != admin,"New admin cannnot be same as current admin");
        address previousadmin = admin ;
        admin =  newAdmin;
        emit OwnershipTransferred(previousadmin,newAdmin);
    }

    
    function withdraw(uint256 _amount)external  override Onlyadmin {
        require(_amount <= address(this).balance, "Insufficient contract balance" );
        payable(admin).transfer(_amount);
        emit Withdrawn(admin, _amount);
    }

    function supportsinterface() external pure returns(bool){
        return true;
    }

    function getMinDeposit() external pure returns(uint256){
        return MinETH;
    }

    function  getContractinfo() external view returns(address contractAdmin,uint256 minDepositAmount,uint256 toalBalance,uint256 userCountinTop3){
        uint256 count = 0;
        for(uint i = 0 ;i<3;i++){
            if(Toupdatedeposits[i] != address(0)){
                count++;
            }
        }
        return(admin,MinETH,address(this).balance,count);
    }







    

}