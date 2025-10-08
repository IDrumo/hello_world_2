#include <iostream>

int main() {
    std::cout << "Hello, World from {{PROJECT_NAME}}!" << std::endl;
    std::cout << "Build type: " << 
#ifdef DEBUG
    "Debug" 
#else
    "Release"
#endif
    << std::endl;
    return 0;
}